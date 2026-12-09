package mx.boveda.backend.suppliers;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.UUID;
import mx.boveda.backend.orders.OrderEventRepository;
import mx.boveda.backend.orders.PaymentOrderRepository;
import mx.boveda.backend.support.IntegrationTest;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;

@IntegrationTest
@TestPropertySource(properties = "boveda.security.accountant-token=contador-prueba")
class SupplierOrderVerificationTest {
    private static final String ADDRESS = "0x7A00000000000000000000000000000000000B01";
    @Autowired MockMvc mvc;
    @Autowired SupplierRepository suppliers;
    @Autowired PaymentOrderRepository orders;
    @Autowired OrderEventRepository orderEvents;
    @Autowired JdbcTemplate jdbc;

    @BeforeEach void cleanBefore() { clean(); }
    @AfterEach void cleanAfter() { clean(); }

    private void clean() {
        jdbc.update("delete from order_events");
        jdbc.update("delete from payment_orders");
        jdbc.update("delete from supplier_events");
        jdbc.update("delete from supplier_destination_changes");
        jdbc.update("delete from suppliers");
    }

    @Test void orderRequiresVerifiedSupplier() throws Exception {
        for (SupplierStatus state : new SupplierStatus[] {SupplierStatus.PENDING_VERIFICATION, SupplierStatus.REJECTED}) {
            Supplier supplier = suppliers.save(new Supplier(UUID.randomUUID(), "Proveedor " + state, "EVM", "USDC",
                    ADDRESS, state));
            mvc.perform(post("/api/orders").header("Authorization", "Bearer contador-prueba")
                            .contentType("application/json")
                            .content("{\"supplierId\":\"" + supplier.getId() + "\",\"amount\":\"10\","
                                    + "\"requestedDestination\":\"" + ADDRESS + "\"}"))
                    .andExpect(status().isUnprocessableEntity())
                    .andExpect(jsonPath("$.error.fields[0].field").value("supplierId"))
                    .andExpect(jsonPath("$.error.fields[0].message").value("El proveedor no está verificado."));
        }
        Supplier verified = suppliers.save(new Supplier(UUID.randomUUID(), "Verificado", "EVM", "USDC", ADDRESS,
                SupplierStatus.VERIFIED));
        mvc.perform(post("/api/orders").header("Authorization", "Bearer contador-prueba")
                        .contentType("application/json")
                        .content("{\"supplierId\":\"" + verified.getId() + "\",\"amount\":\"10\","
                                + "\"requestedDestination\":\"" + ADDRESS + "\"}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.status").value("pending"));
    }
}
