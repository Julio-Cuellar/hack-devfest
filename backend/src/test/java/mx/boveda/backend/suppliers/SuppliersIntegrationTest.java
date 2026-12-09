package mx.boveda.backend.suppliers;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.UUID;
import mx.boveda.backend.support.IntegrationTest;
import mx.boveda.backend.orders.OrderEventRepository;
import mx.boveda.backend.orders.PaymentOrderRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;

@IntegrationTest
@TestPropertySource(properties = {
        "boveda.security.owner-token=supplier-owner-synthetic",
        "boveda.security.accountant-token=supplier-accountant-synthetic"
})
class SuppliersIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired SupplierRepository repository;
    @Autowired PaymentOrderRepository orders;
    @Autowired OrderEventRepository events;

    @BeforeEach void clean() {
        events.deleteAll();
        orders.deleteAll();
        repository.deleteAll();
    }

    @Test void returnsSortedSuppliersWithAllContractFields() throws Exception {
        repository.save(new Supplier(UUID.fromString("00000000-0000-4000-8000-000000000002"),
                "Zeta", "SEPOLIA", "USDC", "0xZ"));
        repository.save(new Supplier(UUID.fromString("00000000-0000-4000-8000-000000000001"),
                "Alfa", "SEPOLIA", "ETH", "0xA"));
        mvc.perform(get("/api/suppliers").header("Authorization", "Bearer supplier-accountant-synthetic"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.items.length()").value(2))
                .andExpect(jsonPath("$.items[0].id").value("00000000-0000-4000-8000-000000000001"))
                .andExpect(jsonPath("$.items[0].name").value("Alfa"))
                .andExpect(jsonPath("$.items[0].network").value("SEPOLIA"))
                .andExpect(jsonPath("$.items[0].asset").value("ETH"))
                .andExpect(jsonPath("$.items[0].registeredDestination").value("0xA"))
                .andExpect(jsonPath("$.items[1].name").value("Zeta"));
    }

    @Test void suppliersRequireAuthentication() throws Exception {
        mvc.perform(get("/api/suppliers")).andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("unauthorized"));
    }
}
