package mx.boveda.backend.orders;

import java.time.Instant;
import mx.boveda.backend.suppliers.Supplier;
import org.springframework.stereotype.Component;

/** Bloquea de forma condicional las órdenes pendientes cuyo destino dejó de estar registrado. */
@Component
public class SupplierChangeOrderBlocker {
    public static final String REASON =
            "La cuenta registrada del proveedor cambió; crea la orden de nuevo con la cuenta nueva.";

    private final PaymentOrderRepository orders;
    private final OrderEventRepository events;

    public SupplierChangeOrderBlocker(PaymentOrderRepository orders, OrderEventRepository events) {
        this.orders = orders;
        this.events = events;
    }

    public int blockPendingOrders(Supplier supplier, String newDestination) {
        int blocked = 0;
        for (PaymentOrder order : orders.findPendingDestinationMismatches(supplier.getId(), supplier.getOrganizationId(), OrderStatus.PENDING,
                newDestination)) {
            int changed = orders.transition(order.getId(), supplier.getOrganizationId(), OrderStatus.PENDING, OrderStatus.BLOCKED, REASON,
                    Instant.now());
            if (changed == 1) {
                events.save(new OrderEvent(orders.getReferenceById(order.getId()), EventType.ORDER_BLOCKED,
                        REASON, null, null));
                blocked++;
            }
        }
        return blocked;
    }
}
