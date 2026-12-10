package mx.boveda.backend.orders;

import jakarta.persistence.EntityManager;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import mx.boveda.backend.common.ApiException;
import mx.boveda.backend.common.FieldError;
import mx.boveda.backend.security.CurrentTenant;
import mx.boveda.backend.suppliers.Supplier;
import mx.boveda.backend.suppliers.SupplierRepository;
import mx.boveda.backend.suppliers.SupplierStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Captura, lectura y rechazo de órdenes. La revisión con Tangem vive en OrderReviewService. */
@Service
public class OrderService {

    private static final String INVALID_DATA = "Hay datos inválidos.";

    private static final Comparator<OrderEvent> CHRONOLOGICAL = Comparator
            .comparing(OrderEvent::getCreatedAt)
            .thenComparingInt(e -> e.getType().ordinal())
            .thenComparing(OrderEvent::getId);

    private final PaymentOrderRepository orders;
    private final OrderEventRepository events;
    private final SupplierRepository suppliers;
    private final EntityManager entityManager;

    public OrderService(PaymentOrderRepository orders, OrderEventRepository events, SupplierRepository suppliers,
                        EntityManager entityManager) {
        this.entityManager = entityManager;
        this.orders = orders;
        this.events = events;
        this.suppliers = suppliers;
    }

    @Transactional
    public OrderResponse create(CreateOrderRequest request) {
        return create(request, CurrentTenant.get().organizationId());
    }

    @Transactional
    public OrderResponse create(CreateOrderRequest request, UUID organizationId) {
        List<FieldError> errors = new ArrayList<>();
        UUID supplierId = parseSupplierId(request.supplierId(), errors);
        BigDecimal amount = parseAmount(request.amount(), errors);
        String destination = parseDestination(request.requestedDestination(), errors);
        if (!errors.isEmpty()) {
            throw ApiException.validation(INVALID_DATA, errors);
        }

        Supplier supplier = suppliers.findByIdAndOrganizationId(supplierId, organizationId)
                .orElseThrow(() -> ApiException.notFound("Proveedor no encontrado."));
        if (supplier.getStatus() != SupplierStatus.VERIFIED) {
            throw ApiException.validation(INVALID_DATA,
                    List.of(new FieldError("supplierId", "El proveedor no está verificado.")));
        }

        boolean matches = OrderRules.sameDestination(destination, supplier.getRegisteredDestination());
        PaymentOrder order = orders.save(new PaymentOrder(supplier, amount, destination,
                matches ? OrderStatus.PENDING : OrderStatus.BLOCKED, matches ? null : OrderRules.BLOCKED_REASON));
        events.save(new OrderEvent(order, EventType.ORDER_CREATED, null, null, null));
        if (!matches) {
            events.save(new OrderEvent(order, EventType.ORDER_BLOCKED, OrderRules.BLOCKED_REASON, null, null));
        }
        return reloaded(order.getId(), organizationId);
    }

    @Transactional(readOnly = true)
    public List<OrderResponse> list() {
        return orders.findAllNewestFirst(CurrentTenant.get().organizationId()).stream()
                .map(o -> OrderResponse.from(o, null)).toList();
    }

    /** Orden actual sin historial: es el cuerpo "order" de los errores 409 y 503. */
    @Transactional(readOnly = true)
    public OrderResponse summary(UUID id) {
        return OrderResponse.from(load(id), null);
    }

    @Transactional(readOnly = true)
    public OrderResponse detail(UUID id) {
        return withEvents(load(id));
    }

    @Transactional
    public OrderResponse reject(UUID id, String rawReason) {
        String reason = rawReason == null ? "" : rawReason.trim();
        if (reason.isEmpty()) {
            throw ApiException.validation(INVALID_DATA,
                    List.of(new FieldError("reason", "El motivo es obligatorio.")));
        }
        if (reason.length() > OrderRules.MAX_TEXT_LENGTH) {
            throw ApiException.validation(INVALID_DATA, List.of(new FieldError("reason",
                    "El motivo no puede pasar de " + OrderRules.MAX_TEXT_LENGTH + " caracteres.")));
        }

        UUID organizationId = CurrentTenant.get().organizationId();
        int updated = orders.transition(id, organizationId, OrderStatus.PENDING, OrderStatus.REJECTED, reason, Instant.now());
        if (updated == 0) {
            PaymentOrder current = load(id);
            throw ApiException.invalidState("Solo se puede rechazar una orden pendiente.",
                    OrderResponse.from(current, null));
        }
        events.save(new OrderEvent(orders.getReferenceById(id), EventType.ORDER_REJECTED, reason, null, null));
        return reloaded(id, organizationId);
    }

    /**
     * Respuesta construida con lo que quedó en la base, no con los objetos en memoria: Instant tiene
     * precisión de nanosegundos y PostgreSQL de microsegundos, y la respuesta debe ser idéntica a la recarga.
     */
    OrderResponse reloaded(UUID id) {
        return reloaded(id, CurrentTenant.get().organizationId());
    }

    private OrderResponse reloaded(UUID id, UUID organizationId) {
        entityManager.flush();
        entityManager.clear();
        return withEvents(load(id, organizationId));
    }

    /** Carga la orden con su proveedor o lanza 404. */
    PaymentOrder load(UUID id) {
        return load(id, CurrentTenant.get().organizationId());
    }

    PaymentOrder load(UUID id, UUID organizationId) {
        return orders.findWithSupplierById(id, organizationId).orElseThrow(OrderService::orderNotFound);
    }

    static ApiException orderNotFound() {
        return ApiException.notFound("La orden no existe.");
    }

    /** Orden con su historial cronológico. */
    OrderResponse withEvents(PaymentOrder order) {
        List<OrderEvent> history = new ArrayList<>(events.findByOrderId(order.getId(), order.getOrganizationId()));
        history.sort(CHRONOLOGICAL);
        return OrderResponse.from(order, history);
    }

    private static UUID parseSupplierId(String raw, List<FieldError> errors) {
        if (raw == null || raw.isBlank()) {
            errors.add(new FieldError("supplierId", "El proveedor es obligatorio."));
            return null;
        }
        try {
            return UUID.fromString(raw.trim());
        } catch (IllegalArgumentException e) {
            errors.add(new FieldError("supplierId", "El identificador del proveedor no es válido."));
            return null;
        }
    }

    private static BigDecimal parseAmount(String raw, List<FieldError> errors) {
        String message = "Debe ser un decimal mayor que cero con la precisión del activo.";
        if (raw == null || !OrderRules.DECIMAL.matcher(raw).matches()) {
            errors.add(new FieldError("amount", message));
            return null;
        }
        BigDecimal value = new BigDecimal(raw);
        boolean tooPrecise = value.scale() > OrderRules.MAX_AMOUNT_SCALE;
        boolean tooLarge = value.precision() - value.scale() > OrderRules.MAX_AMOUNT_INTEGER_DIGITS;
        if (value.signum() <= 0 || tooPrecise || tooLarge) {
            errors.add(new FieldError("amount", message));
            return null;
        }
        return value;
    }

    private static String parseDestination(String raw, List<FieldError> errors) {
        if (raw == null || !OrderRules.EVM_ADDRESS.matcher(raw).matches()) {
            errors.add(new FieldError("requestedDestination",
                    "Debe ser una dirección 0x seguida de 40 caracteres hexadecimales."));
            return null;
        }
        return raw;
    }
}
