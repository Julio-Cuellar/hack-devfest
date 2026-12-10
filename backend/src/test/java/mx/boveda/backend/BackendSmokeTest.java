package mx.boveda.backend;

import static org.assertj.core.api.Assertions.assertThat;

import java.math.BigDecimal;
import java.util.UUID;
import mx.boveda.backend.orders.EventType;
import mx.boveda.backend.orders.OrderEvent;
import mx.boveda.backend.orders.OrderEventRepository;
import mx.boveda.backend.orders.OrderStatus;
import mx.boveda.backend.orders.PaymentOrder;
import mx.boveda.backend.orders.PaymentOrderRepository;
import mx.boveda.backend.suppliers.Supplier;
import mx.boveda.backend.suppliers.SupplierRepository;
import mx.boveda.backend.support.IntegrationTest;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;

@IntegrationTest
class BackendSmokeTest {

    @Autowired SupplierRepository suppliers;
    @Autowired PaymentOrderRepository orders;
    @Autowired OrderEventRepository events;
    @Autowired JdbcTemplate jdbc;

    @Test
    void persistsAnOrderWithItsEventAndStoresEnumsAsSpecValues() {
        Supplier s = suppliers.save(new Supplier(UUID.randomUUID(), "Proveedor de prueba", "SEPOLIA", "USDC",
                "0x7A00000000000000000000000000000000000B01"));
        PaymentOrder o = orders.save(new PaymentOrder(s, new BigDecimal("1500.00"), s.getRegisteredDestination(),
                OrderStatus.PENDING, null));
        events.save(new OrderEvent(o, EventType.ORDER_CREATED, null, null, null));

        String status = jdbc.queryForObject("select status from payment_orders where id = ?", String.class, o.getId());
        String type = jdbc.queryForObject("select type from order_events where order_id = ?", String.class, o.getId());

        assertThat(status).isEqualTo("pending");
        assertThat(type).isEqualTo("order_created");
        assertThat(orders.findById(o.getId())).get().extracting(PaymentOrder::getRegisteredDestinationSnapshot)
                .isEqualTo(s.getRegisteredDestination());
    }
}
