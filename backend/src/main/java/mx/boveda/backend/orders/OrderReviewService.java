package mx.boveda.backend.orders;

import java.time.Instant;
import java.util.UUID;
import mx.boveda.backend.common.ApiException;
import mx.boveda.backend.security.CurrentTenant;
import mx.boveda.backend.tangem.IntegrationMode;
import mx.boveda.backend.tangem.TangemGateway;
import mx.boveda.backend.tangem.TangemGateway.Connection;
import mx.boveda.backend.tangem.TangemGateway.IntegrationStatus;
import mx.boveda.backend.tangem.TangemGateway.ReviewRequest;
import mx.boveda.backend.tangem.TangemGateway.ReviewResult;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Solicitud de revisión a Tangem. Este servicio NO es transaccional: la llamada al gateway ocurre fuera de
 * cualquier transacción, y cada paso de base de datos usa su propia transacción corta (TransactionTemplate,
 * para evitar la trampa de la autoinvocación de @Transactional):
 *   revalidar -> (sin conexión: evento) -> TX1 reclamo atómico -> gateway -> TX2 resultado.
 */
@Service
public class OrderReviewService {

    private static final Logger log = LoggerFactory.getLogger(OrderReviewService.class);
    private static final String IN_PROGRESS = "Ya hay una solicitud en curso para esta orden.";
    private static final String UNCONFIRMED_DETAIL =
            "No se pudo confirmar el resultado de Tangem; verifica el estado antes de reintentar.";

    private final OrderService orderService;
    private final PaymentOrderRepository orders;
    private final OrderEventRepository events;
    private final TangemGateway gateway;
    private final TransactionTemplate tx;

    public OrderReviewService(OrderService orderService, PaymentOrderRepository orders, OrderEventRepository events,
                              TangemGateway gateway, TransactionTemplate tx) {
        this.orderService = orderService;
        this.orders = orders;
        this.events = events;
        this.gateway = gateway;
        this.tx = tx;
    }

    public ReviewResponse review(UUID id) {
        UUID organizationId = CurrentTenant.get().organizationId();
        PaymentOrder order = orderService.load(id);

        if (order.getStatus() != OrderStatus.PENDING) {
            throw ApiException.invalidState(messageFor(order.getStatus()), OrderResponse.from(order, null));
        }

        // Revalidación: el destino persistido debe seguir coincidiendo con la copia del registrado.
        if (!OrderRules.sameDestination(order.getRequestedDestination(), order.getRegisteredDestinationSnapshot())) {
            tx.executeWithoutResult(s -> {
                if (orders.transition(id, organizationId, OrderStatus.PENDING, OrderStatus.BLOCKED, OrderRules.BLOCKED_REASON,
                        Instant.now()) == 1) {
                    events.save(new OrderEvent(orders.getReferenceById(id), EventType.ORDER_BLOCKED,
                            OrderRules.BLOCKED_REASON, null, null));
                }
            });
            throw conflictWithCurrent(id, "La orden fue bloqueada: " + OrderRules.BLOCKED_REASON);
        }

        IntegrationStatus integration = gateway.status();
        if (integration == null || integration.status() == Connection.NOT_CONNECTED) {
            tx.executeWithoutResult(s -> events.save(new OrderEvent(orders.getReferenceById(id),
                    EventType.REVIEW_UNAVAILABLE, OrderRules.TANGEM_PENDING_REASON, null, null)));
            throw ApiException.tangemNotConnected(orderService.summary(id));
        }

        // TX1: reclamo atómico. Solo una solicitud pasa de pending a review_in_progress.
        UUID attempt = UUID.randomUUID();
        Boolean claimed = tx.execute(s -> {
            if (orders.claim(id, organizationId, OrderStatus.PENDING, OrderStatus.REVIEW_IN_PROGRESS, attempt, Instant.now()) == 0) {
                return false;
            }
            events.save(new OrderEvent(orders.getReferenceById(id), EventType.REVIEW_STARTED, null, null, null));
            return true;
        });
        if (!Boolean.TRUE.equals(claimed)) {
            throw conflictWithCurrent(id, IN_PROGRESS);
        }

        // Fuera de toda transacción, con los datos persistidos de la orden.
        ReviewResult result = callGateway(order, attempt, integration);

        // TX2: resultado y evento juntos, solo si el intento sigue siendo el nuestro.
        Outcome outcome = Outcome.of(result);
        tx.executeWithoutResult(s -> {
            int updated = orders.completeAttempt(id, organizationId, attempt, OrderStatus.REVIEW_IN_PROGRESS, outcome.status(),
                    Instant.now());
            if (updated == 1) {
                events.save(new OrderEvent(orders.getReferenceById(id), outcome.event(),
                        OrderRules.truncate(outcome.eventReason()), OrderRules.truncate(outcome.reference()),
                        result.mode()));
            } else {
                log.warn("El intento {} de la orden {} ya no estaba en curso; el resultado no se aplicó", attempt, id);
            }
        });

        return new ReviewResponse(orderService.detail(id), outcome.name(), outcome.result(),
                ReviewResponse.Integration.of(result.mode()));
    }

    private ReviewResult callGateway(PaymentOrder order, UUID attempt, IntegrationStatus integration) {
        ReviewRequest request = new ReviewRequest(order.getId(), attempt, order.getNetwork(), order.getAsset(),
                OrderRules.normalizeAmount(order.getAmount()), order.getRequestedDestination());
        try {
            ReviewResult result = gateway.requestReview(request);
            if (result != null) {
                return result;
            }
            log.warn("El gateway devolvió null para la orden {}; se trata como incierto", order.getId());
        } catch (RuntimeException e) {
            log.warn("El gateway lanzó {} para la orden {}; se trata como incierto", e.getClass().getSimpleName(),
                    order.getId());
        }
        IntegrationMode mode = integration.status() == Connection.SIMULATED ? IntegrationMode.SIMULATED
                : IntegrationMode.REAL;
        return new ReviewResult.Uncertain(UNCONFIRMED_DETAIL, mode);
    }

    private ApiException conflictWithCurrent(UUID id, String message) {
        return ApiException.invalidState(message, orderService.summary(id));
    }

    private static String messageFor(OrderStatus status) {
        return switch (status) {
            case BLOCKED -> "La orden está bloqueada y no se puede revisar.";
            case REVIEW_IN_PROGRESS -> IN_PROGRESS;
            default -> "La orden no está pendiente de revisión.";
        };
    }

    /** Qué guardar y qué responder para cada resultado del gateway. */
    private record Outcome(String name, OrderStatus status, EventType event, String eventReason, String reference,
                           String result) {

        static Outcome of(ReviewResult result) {
            return switch (result) {
                case ReviewResult.Confirmed c -> new Outcome("confirmed", OrderStatus.REVIEW_REQUESTED,
                        EventType.REVIEW_REQUESTED, null, c.reference(), null);
                case ReviewResult.ReadOnly r -> new Outcome("read_only", OrderStatus.PENDING,
                        EventType.REVIEW_READ_ONLY, r.detail(), null, r.detail());
                case ReviewResult.Failed f -> new Outcome("failed", OrderStatus.PENDING,
                        EventType.REVIEW_FAILED, f.reason(), null, f.reason());
                case ReviewResult.Uncertain u -> new Outcome("uncertain", OrderStatus.REVIEW_UNCONFIRMED,
                        EventType.REVIEW_UNCONFIRMED, u.detail(), null, u.detail());
            };
        }
    }
}
