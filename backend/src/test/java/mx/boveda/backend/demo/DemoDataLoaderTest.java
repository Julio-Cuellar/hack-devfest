package mx.boveda.backend.demo;

import static org.assertj.core.api.Assertions.assertThat;

import mx.boveda.backend.orders.OrderEventRepository;
import mx.boveda.backend.orders.OrderService;
import mx.boveda.backend.orders.OrderStatus;
import mx.boveda.backend.orders.PaymentOrderRepository;
import mx.boveda.backend.suppliers.SupplierRepository;
import mx.boveda.backend.suppliers.SupplierEventRepository;
import mx.boveda.backend.suppliers.SupplierService;
import mx.boveda.backend.suppliers.SupplierStatus;
import mx.boveda.backend.support.IntegrationTest;
import mx.boveda.backend.tenancy.Organization;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;

@IntegrationTest
class DemoDataLoaderTest {

    @Autowired SupplierRepository suppliers;
    @Autowired SupplierService supplierService;
    @Autowired SupplierEventRepository supplierEvents;
    @Autowired PaymentOrderRepository orders;
    @Autowired OrderEventRepository events;
    @Autowired OrderService orderService;
    @Autowired JdbcTemplate jdbc;

    @BeforeEach
    void cleanBefore() {
        clean();
    }

    @AfterEach void cleanAfter() { clean(); }
    private void clean() {
        jdbc.update("delete from order_events");
        jdbc.update("delete from payment_orders");
        jdbc.update("delete from supplier_events");
        jdbc.update("delete from supplier_destination_changes");
        jdbc.update("delete from suppliers");
    }

    @Test
    void seedsOneSupplierAndOrdersAAndBCreatedThroughTheService() throws Exception {
        new DemoDataLoader(supplierService, orderService).run(null);

        assertThat(suppliers.findById(DemoDataLoader.SUPPLIER_ID)).isPresent();
        assertThat(suppliers.count()).isEqualTo(2);
        assertThat(suppliers.findById(DemoDataLoader.SUPPLIER_ID).orElseThrow().getStatus())
                .isEqualTo(SupplierStatus.VERIFIED);
        assertThat(suppliers.findById(DemoDataLoader.NEW_SUPPLIER_ID).orElseThrow().getStatus())
                .isEqualTo(SupplierStatus.PENDING_VERIFICATION);
        assertThat(supplierEvents.count()).isEqualTo(3);
        var all = orders.findAllNewestFirst(Organization.DEMO_ID);
        assertThat(all).hasSize(2);
        assertThat(all).extracting(o -> o.getStatus())
                .containsExactlyInAnyOrder(OrderStatus.BLOCKED, OrderStatus.PENDING);
        var blocked = all.stream().filter(o -> o.getStatus() == OrderStatus.BLOCKED).findFirst().orElseThrow();
        assertThat(blocked.getRequestedDestination()).isNotEqualToIgnoringCase(blocked.getRegisteredDestinationSnapshot());
        var pending = all.stream().filter(o -> o.getStatus() == OrderStatus.PENDING).findFirst().orElseThrow();
        assertThat(pending.getRequestedDestination()).isEqualToIgnoringCase(pending.getRegisteredDestinationSnapshot());
        // Mismo proveedor, red, activo e importe; solo cambia el destino (SPEC-001)
        assertThat(blocked.getSupplier().getId()).isEqualTo(pending.getSupplier().getId());
        assertThat(blocked.getAmount()).isEqualByComparingTo(pending.getAmount());
        assertThat(blocked.getNetwork()).isEqualTo(pending.getNetwork());
        assertThat(blocked.getAsset()).isEqualTo(pending.getAsset());
    }

    @Test
    void usesTheSameExampleDataAsTheFrontendWalkthrough() throws Exception {
        new DemoDataLoader(supplierService, orderService).run(null);

        var supplier = suppliers.findById(DemoDataLoader.SUPPLIER_ID).orElseThrow();
        assertThat(supplier.getName()).isEqualTo("Proveedor Demo");
        assertThat(supplier.getRegisteredDestination()).isEqualTo("0x5aAeb6053F3E94C9b9A09f33669435E7Ef1BeAed");
        assertThat(supplier.getNetwork()).isEqualTo("EVM · red de prueba (por confirmar)");
        assertThat(supplier.getAsset()).isEqualTo("USDC (prueba)");
        var blocked = orders.findAllNewestFirst(Organization.DEMO_ID).stream()
                .filter(o -> o.getStatus() == OrderStatus.BLOCKED).findFirst().orElseThrow();
        assertThat(blocked.getRequestedDestination()).isEqualTo("0x5aAeb6053F3E94C9b9A09f33669435E7Ef1BeAe9");
        assertThat(blocked.getAmount()).isEqualByComparingTo("1250.00");
    }

    @Test
    void runningTwiceDoesNotDuplicateData() throws Exception {
        var loader = new DemoDataLoader(supplierService, orderService);
        loader.run(null);
        loader.run(null);

        assertThat(suppliers.count()).isEqualTo(2);
        assertThat(orders.count()).isEqualTo(2);
    }
}
