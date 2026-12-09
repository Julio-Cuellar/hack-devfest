package mx.boveda.backend.orders;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import mx.boveda.backend.common.ApiException;
import mx.boveda.backend.common.FieldError;
import mx.boveda.backend.suppliers.Supplier;
import mx.boveda.backend.suppliers.SupplierRepository;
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

    public OrderService(PaymentOrderRepository orders, OrderEventRepository events, SupplierRepository suppliers) {
        this.orders = orders;
        this.events = events;
        this.suppliers = suppliers;
    }

    @Transactional
    public OrderResponse create(CreateOrderRequest request) {
        List<FieldError> errors = new ArrayList<>();
        UUID supplierId = parseSupplierId(request.supplierId(), errors);
        BigDecimal amount = parseAmount(request.amount(), errors);
        String destination = parseDestination(request.requestedDestination(), errors);
        if (!errors.isEmpty()) {
            throw ApiException.validation(INVALID_DATA, errors);
        }

        Supplier supplier = suppliers.findById(supplierId)
                .orElseThrow(() -> ApiException.notFound("El proveedor no existe."));

        boolean matches = OrderRules.sameDestination(destination, supplier.getRegisteredDestination());
        PaymentOrder order = orders.save(new PaymentOrder(supplier, amount, destination,
                matches ? OrderStatus.PENDING : OrderStatus.BLOCKED, matches ? null : OrderRules.BLOCKED_REASON));
        events.save(new OrderEvent(order, EventType.ORDER_CREATED, null, null, null));
        if (!matches) {
            events.save(new OrderEvent(order, EventType.ORDER_BLOCKED, OrderRules.BLOCKED_REASON, null, null));
        }
        return withEvents(order);
    }

    /** Orden con su historial cronológico. */
    OrderResponse withEvents(PaymentOrder order) {
        List<OrderEvent> history = new ArrayList<>(events.findByOrderId(order.getId()));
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
