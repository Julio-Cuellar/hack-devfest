package mx.boveda.backend.suppliers;

import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.containsInAnyOrder;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
import java.util.UUID;
import java.util.concurrent.Executors;
import mx.boveda.backend.orders.OrderEventRepository;
import mx.boveda.backend.orders.PaymentOrderRepository;
import mx.boveda.backend.support.IntegrationTest;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

@IntegrationTest
@TestPropertySource(properties = {
        "boveda.security.owner-token=supplier-owner-synthetic",
        "boveda.security.accountant-token=supplier-accountant-synthetic"
})
class SuppliersIntegrationTest {
    private static final String ADDRESS = "0x5aAeb6053F3E94C9b9A09f33669435E7Ef1BeAed";
    @Autowired MockMvc mvc;
    @Autowired SupplierRepository repository;
    @Autowired SupplierEventRepository supplierEvents;
    @Autowired SupplierDestinationChangeRepository changes;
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

    @Test void listsContractFieldsInNameOrder() throws Exception {
        repository.save(new Supplier(UUID.randomUUID(), "Zeta", "SEPOLIA", "USDC", ADDRESS));
        repository.save(new Supplier(UUID.randomUUID(), "Alfa", "SEPOLIA", "ETH", ADDRESS));
        mvc.perform(get("/api/suppliers").header("Authorization", "Bearer supplier-accountant-synthetic"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.items.length()").value(2))
                .andExpect(jsonPath("$.items[0].name").value("Alfa"))
                .andExpect(jsonPath("$.items[0].status").value("verified"))
                .andExpect(jsonPath("$.items[0].createdAt").isNotEmpty())
                .andExpect(jsonPath("$.items[0].pendingChange").value(org.hamcrest.Matchers.nullValue()));
    }

    @Test void createsSupplierWithCreatedEventAndTrimmedName() throws Exception {
        mvc.perform(post("/api/suppliers").header("Authorization", "Bearer supplier-accountant-synthetic")
                        .contentType(MediaType.APPLICATION_JSON).content(body("  Nuevo  ", "EVM", "USDC", ADDRESS)))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.name").value("Nuevo"))
                .andExpect(jsonPath("$.status").value("pending_verification"))
                .andExpect(jsonPath("$.events[0].type").value("supplier_created"));
    }

    @Test void ownerCanCreateSupplierAndAuthenticationIsRequired() throws Exception {
        mvc.perform(post("/api/suppliers").header("Authorization", "Bearer supplier-owner-synthetic")
                        .contentType(MediaType.APPLICATION_JSON).content(body("Dueño", "EVM", "USDC", ADDRESS)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.name").value("Dueño"))
                .andExpect(jsonPath("$.status").value("pending_verification"));
        mvc.perform(post("/api/suppliers").contentType(MediaType.APPLICATION_JSON)
                        .content(body("Nuevo", "EVM", "USDC", ADDRESS))).andExpect(status().isUnauthorized());
    }

    @Test void validatesAllFieldsAndCaseInsensitiveDuplicateName() throws Exception {
        mvc.perform(post("/api/suppliers").header("Authorization", "Bearer supplier-accountant-synthetic")
                        .contentType(MediaType.APPLICATION_JSON).content(body(" ", "", "", "bad")))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.error.fields[*].field").value(containsInAnyOrder(
                        "name", "network", "asset", "registeredDestination")));
        create("Proveedor");
        mvc.perform(post("/api/suppliers").header("Authorization", "Bearer supplier-accountant-synthetic")
                        .contentType(MediaType.APPLICATION_JSON).content(body("proveedor", "EVM", "USDC", ADDRESS)))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.error.fields[0].field").value("name"));
    }

    @Test void getsSupplierDetailAndReturnsNotFound() throws Exception {
        Supplier supplier = repository.save(new Supplier(UUID.randomUUID(), "Detalle", "EVM", "USDC", ADDRESS,
                SupplierStatus.PENDING_VERIFICATION));
        supplierEvents.save(new SupplierEvent(supplier, SupplierEventType.SUPPLIER_CREATED, null, null));
        mvc.perform(get("/api/suppliers/" + supplier.getId())
                        .header("Authorization", "Bearer supplier-accountant-synthetic"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.events[0].type").value("supplier_created"));
        mvc.perform(get("/api/suppliers/" + UUID.randomUUID())
                        .header("Authorization", "Bearer supplier-accountant-synthetic"))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.error.message").value("Proveedor no encontrado."));
    }

    @Test void detailIncludesPendingChangeFromItsRepository() throws Exception {
        Supplier supplier = repository.save(new Supplier(UUID.randomUUID(), "Con cambio", "EVM", "USDC", ADDRESS,
                SupplierStatus.VERIFIED));
        var change = changes.save(new SupplierDestinationChange(supplier,
                "0x7A00000000000000000000000000000000000B01", "Actualización de cuenta"));
        mvc.perform(get("/api/suppliers/" + supplier.getId())
                        .header("Authorization", "Bearer supplier-accountant-synthetic"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.pendingChange.id").value(change.getId().toString()))
                .andExpect(jsonPath("$.destinationChanges[0].status").value("pending"));
    }

    @Test void ownerCanVerifyOnceAndRejectNeedsReason() throws Exception {
        Supplier supplier = repository.save(new Supplier(UUID.randomUUID(), "Pendiente", "EVM", "USDC", ADDRESS,
                SupplierStatus.PENDING_VERIFICATION));
        mvc.perform(post("/api/suppliers/" + supplier.getId() + "/verify")
                        .header("Authorization", "Bearer supplier-owner-synthetic"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("verified"))
                .andExpect(jsonPath("$.events[0].type").value("supplier_verified"));
        mvc.perform(post("/api/suppliers/" + supplier.getId() + "/verify")
                        .header("Authorization", "Bearer supplier-owner-synthetic"))
                .andExpect(status().isConflict());
        Supplier second = repository.save(new Supplier(UUID.randomUUID(), "Pendiente 2", "EVM", "USDC", ADDRESS,
                SupplierStatus.PENDING_VERIFICATION));
        mvc.perform(post("/api/suppliers/" + second.getId() + "/reject")
                        .header("Authorization", "Bearer supplier-owner-synthetic")
                        .contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\"  \"}"))
                .andExpect(status().isUnprocessableEntity());
        mvc.perform(post("/api/suppliers/" + second.getId() + "/reject")
                        .header("Authorization", "Bearer supplier-owner-synthetic")
                        .contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\"Documentación incompleta\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("rejected"))
                .andExpect(jsonPath("$.events[0].reason").value("Documentación incompleta"));
    }

    @Test void nameLengthAndTextLengthBoundariesAreValidated() throws Exception {
        for (String name : new String[] {"x", "n".repeat(121)}) {
            mvc.perform(post("/api/suppliers").header("Authorization", "Bearer supplier-accountant-synthetic")
                            .contentType(MediaType.APPLICATION_JSON).content(body(name, "EVM", "USDC", ADDRESS)))
                    .andExpect(status().isUnprocessableEntity())
                    .andExpect(jsonPath("$.error.fields[0].field").value("name"));
        }
        mvc.perform(post("/api/suppliers").header("Authorization", "Bearer supplier-accountant-synthetic")
                        .contentType(MediaType.APPLICATION_JSON).content(body("Nombre", "n".repeat(256), "USDC", ADDRESS)))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.error.fields[*].field").value(contains("network")));
    }

    @Test void concurrentCaseInsensitiveDuplicateNamesCreateOnlyOneRow() throws Exception {
        var pool = Executors.newFixedThreadPool(2);
        try {
            var first = pool.submit(() -> createResult("Nombre Único"));
            var second = pool.submit(() -> createResult("nombre único"));
            int a = first.get().getResponse().getStatus();
            int b = second.get().getResponse().getStatus();
            org.assertj.core.api.Assertions.assertThat(List.of(a, b)).containsExactlyInAnyOrder(201, 422);
            org.assertj.core.api.Assertions.assertThat(repository.count()).isEqualTo(1);
        } finally { pool.shutdownNow(); }
    }

    private MvcResult createResult(String name) throws Exception {
        return mvc.perform(post("/api/suppliers").header("Authorization", "Bearer supplier-accountant-synthetic")
                .contentType(MediaType.APPLICATION_JSON).content(body(name, "EVM", "USDC", ADDRESS))).andReturn();
    }

    @Test void concurrentVerificationTransitionsOnlyOnce() throws Exception {
        Supplier supplier = repository.save(new Supplier(UUID.randomUUID(), "Concurrente", "EVM", "USDC", ADDRESS,
                SupplierStatus.PENDING_VERIFICATION));
        var pool = Executors.newFixedThreadPool(8);
        try {
            var calls = java.util.stream.IntStream.range(0, 8).mapToObj(i -> pool.submit(() -> mvc.perform(
                    post("/api/suppliers/" + supplier.getId() + "/verify")
                            .header("Authorization", "Bearer supplier-owner-synthetic")).andReturn()
                    .getResponse().getStatus())).toList();
            var results = new java.util.ArrayList<Integer>();
            for (var call : calls) results.add(call.get());
            org.assertj.core.api.Assertions.assertThat(results).filteredOn(code -> code == 200).hasSize(1);
            org.assertj.core.api.Assertions.assertThat(results).filteredOn(code -> code == 409).hasSize(7);
        } finally { pool.shutdownNow(); }
    }

    private void create(String name) throws Exception {
        mvc.perform(post("/api/suppliers").header("Authorization", "Bearer supplier-accountant-synthetic")
                .contentType(MediaType.APPLICATION_JSON).content(body(name, "EVM", "USDC", ADDRESS)))
                .andExpect(status().isCreated());
    }

    private static String body(String name, String network, String asset, String address) {
        return "{\"name\":\"" + name + "\",\"network\":\"" + network + "\",\"asset\":\"" + asset
                + "\",\"registeredDestination\":\"" + address + "\"}";
    }
}
