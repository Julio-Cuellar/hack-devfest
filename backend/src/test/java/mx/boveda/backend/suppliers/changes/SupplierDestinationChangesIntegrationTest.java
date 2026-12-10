package mx.boveda.backend.suppliers.changes;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.user;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import mx.boveda.backend.orders.EventType;
import mx.boveda.backend.orders.OrderEvent;
import mx.boveda.backend.orders.OrderEventRepository;
import mx.boveda.backend.orders.OrderStatus;
import mx.boveda.backend.orders.PaymentOrder;
import mx.boveda.backend.orders.PaymentOrderRepository;
import mx.boveda.backend.suppliers.ChangeStatus;
import mx.boveda.backend.suppliers.Supplier;
import mx.boveda.backend.suppliers.SupplierDestinationChange;
import mx.boveda.backend.suppliers.SupplierDestinationChangeRepository;
import mx.boveda.backend.suppliers.SupplierEventRepository;
import mx.boveda.backend.suppliers.SupplierRepository;
import mx.boveda.backend.suppliers.SupplierStatus;
import mx.boveda.backend.support.IntegrationTest;
import mx.boveda.backend.tenancy.Organization;
import mx.boveda.backend.tangem.TangemGateway;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.RequestPostProcessor;

@IntegrationTest
class SupplierDestinationChangesIntegrationTest {
    private static final String OLD = "0x7A00000000000000000000000000000000000B01";
    private static final String NEW = "0x7A00000000000000000000000000000000000BAD";
    private static final String OTHER = "0x7A00000000000000000000000000000000000ACE";
    private static final String REASON = "Actualización de cuenta bancaria";
    private static final String BLOCK_REASON =
            "La cuenta registrada del proveedor cambió; crea la orden de nuevo con la cuenta nueva.";

    @Autowired MockMvc mvc;
    @Autowired JdbcTemplate jdbc;
    @Autowired SupplierRepository suppliers;
    @Autowired SupplierDestinationChangeRepository changes;
    @Autowired SupplierEventRepository supplierEvents;
    @Autowired PaymentOrderRepository orders;
    @Autowired OrderEventRepository orderEvents;
    @MockitoBean TangemGateway gateway;

    private Supplier supplier;

    @BeforeEach void cleanBefore() {
        clean();
        supplier = suppliers.save(new Supplier(UUID.randomUUID(), "Proveedor", "SEPOLIA", "USDC", OLD));
    }

    @AfterEach void cleanAfter() { clean(); }

    private void clean() {
        jdbc.update("delete from order_events");
        jdbc.update("delete from payment_orders");
        jdbc.update("delete from supplier_events");
        jdbc.update("delete from supplier_destination_changes");
        jdbc.update("delete from suppliers");
    }

    /** Autenticación de prueba con el mismo contexto de organización que pone el filtro real (organización demo). */
    private static RequestPostProcessor as(String name, mx.boveda.backend.security.Role role) {
        var auth = new org.springframework.security.authentication.UsernamePasswordAuthenticationToken(name, null,
                java.util.List.of(new org.springframework.security.core.authority.SimpleGrantedAuthority(role.authority())));
        auth.setDetails(mx.boveda.backend.security.TenantContext.demo(role));
        return org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.authentication(auth);
    }
    private static RequestPostProcessor owner() { return as("owner-test", mx.boveda.backend.security.Role.OWNER); }
    private static RequestPostProcessor accountant() { return as("accountant-test", mx.boveda.backend.security.Role.ACCOUNTANT); }
    private String requestPath() { return "/api/suppliers/" + supplier.getId() + "/destination-changes"; }
    private String body(String destination, String reason) {
        return "{\"newDestination\":\"" + destination + "\",\"reason\":\"" + reason + "\"}";
    }
    private UUID createPendingChange() throws Exception {
        String response = mvc.perform(post(requestPath()).with(accountant()).contentType(MediaType.APPLICATION_JSON)
                        .content(body(NEW, REASON)))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        // El detalle va aplanado: el primer "id" es el del proveedor; el de la solicitud está en pendingChange.id.
        return UUID.fromString(com.jayway.jsonpath.JsonPath.<String>read(response, "$.pendingChange.id"));
    }
    private PaymentOrder seedOrder(OrderStatus state, String destination) {
        PaymentOrder order = orders.save(new PaymentOrder(supplier, new BigDecimal("1500.00"), destination, state, null));
        orderEvents.save(new OrderEvent(order, EventType.ORDER_CREATED, null, null, null));
        return order;
    }

    @Test void requestValidatesRoleSupplierStateAndFields() throws Exception {
        mvc.perform(post(requestPath()).with(accountant()).contentType(MediaType.APPLICATION_JSON).content(body(NEW, REASON)))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.events[0].type").value("destination_change_requested"))
                .andExpect(jsonPath("$.events[0].reason").value(REASON)).andExpect(jsonPath("$.pendingChange.id").exists());
        mvc.perform(post(requestPath()).with(owner()).contentType(MediaType.APPLICATION_JSON).content("{}"))
                .andExpect(status().isForbidden());
        mvc.perform(post(requestPath()).contentType(MediaType.APPLICATION_JSON).content(body(NEW, REASON)))
                .andExpect(status().isUnauthorized());
        mvc.perform(post("/api/suppliers/" + UUID.randomUUID() + "/destination-changes").with(accountant())
                        .contentType(MediaType.APPLICATION_JSON).content(body(NEW, REASON)))
                .andExpect(status().isNotFound());
        supplier.setStatus(SupplierStatus.PENDING_VERIFICATION);
        suppliers.save(supplier);
        mvc.perform(post(requestPath()).with(accountant()).contentType(MediaType.APPLICATION_JSON).content(body(NEW, REASON)))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.error.message").value("Solo se puede cambiar la cuenta de un proveedor verificado."));
        supplier.setStatus(SupplierStatus.VERIFIED);
        suppliers.save(supplier);
        mvc.perform(post(requestPath()).with(accountant()).contentType(MediaType.APPLICATION_JSON).content(body(OLD.toLowerCase(), REASON)))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.error.fields[0].field").value("newDestination"));
        mvc.perform(post(requestPath()).with(accountant()).contentType(MediaType.APPLICATION_JSON).content(body("mal", REASON)))
                .andExpect(status().isUnprocessableEntity());
        mvc.perform(post(requestPath()).with(accountant()).contentType(MediaType.APPLICATION_JSON).content(body(NEW, "")))
                .andExpect(status().isUnprocessableEntity());
        // La solicitud del inicio de la prueba sigue pendiente: otra debe dar 409.
        mvc.perform(post(requestPath()).with(accountant()).contentType(MediaType.APPLICATION_JSON).content(body(OTHER, REASON)))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.error.message").value("Ya hay un cambio de cuenta pendiente."));
    }

    @Test void onlyOneOfEightConcurrentRequestsCanRemainPending() throws Exception {
        ExecutorService pool = Executors.newFixedThreadPool(8);
        try {
            List<Callable<Integer>> tasks = new ArrayList<>();
            for (int i = 0; i < 8; i++) tasks.add(() -> mvc.perform(post(requestPath()).with(accountant())
                    .contentType(MediaType.APPLICATION_JSON).content(body(NEW, REASON))).andReturn().getResponse().getStatus());
            List<Future<Integer>> results = pool.invokeAll(tasks);
            assertThat(results.stream().map(this::statusOf).toList()).containsExactlyInAnyOrder(201, 409, 409, 409, 409, 409, 409, 409);
            assertThat(changes.findPendingBySupplierId(supplier.getId(), Organization.DEMO_ID)).isPresent();
        } finally { pool.shutdownNow(); }
    }

    private int statusOf(Future<Integer> future) {
        try { return future.get(); } catch (Exception e) { throw new AssertionError(e); }
    }

    @Test void approveChangesDestinationAndOnlyBlocksPendingMismatches() throws Exception {
        PaymentOrder matching = seedOrder(OrderStatus.PENDING, NEW.toLowerCase());
        PaymentOrder old1 = seedOrder(OrderStatus.PENDING, OLD);
        PaymentOrder old2 = seedOrder(OrderStatus.PENDING, OLD.toLowerCase());
        PaymentOrder blocked = seedOrder(OrderStatus.BLOCKED, OLD);
        PaymentOrder reviewing = seedOrder(OrderStatus.REVIEW_IN_PROGRESS, OLD);
        PaymentOrder requested = seedOrder(OrderStatus.REVIEW_REQUESTED, OLD);
        PaymentOrder rejected = seedOrder(OrderStatus.REJECTED, OLD);
        UUID changeId = createPendingChange();
        mvc.perform(post(requestPath() + "/" + changeId + "/approve").with(owner()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.blockedOrders").value(2))
                .andExpect(jsonPath("$.supplier.registeredDestination").value(NEW));
        assertThat(changes.findById(changeId)).get().extracting(SupplierDestinationChange::getStatus).isEqualTo(ChangeStatus.APPROVED);
        assertThat(orderStatus(matching)).isEqualTo("pending");
        for (PaymentOrder order : List.of(old1, old2)) {
            assertThat(orderStatus(order)).isEqualTo("blocked");
            assertThat(jdbc.queryForObject("select reason from payment_orders where id = ?", String.class, order.getId())).isEqualTo(BLOCK_REASON);
            assertThat(jdbc.queryForObject("select count(*) from order_events where order_id = ? and type = 'order_blocked' and reason = ?",
                    Integer.class, order.getId(), BLOCK_REASON)).isEqualTo(1);
        }
        assertThat(orderStatus(blocked)).isEqualTo("blocked");
        assertThat(orderStatus(reviewing)).isEqualTo("review_in_progress");
        assertThat(orderStatus(requested)).isEqualTo("review_requested");
        assertThat(orderStatus(rejected)).isEqualTo("rejected");
        mvc.perform(post(requestPath() + "/" + changeId + "/approve").with(owner())).andExpect(status().isConflict());
        mvc.perform(post(requestPath() + "/" + changeId + "/approve").with(accountant())).andExpect(status().isForbidden());
        mvc.perform(post(requestPath() + "/" + UUID.randomUUID() + "/approve").with(owner())).andExpect(status().isNotFound());
    }

    private String orderStatus(PaymentOrder order) {
        return jdbc.queryForObject("select status from payment_orders where id = ?", String.class, order.getId());
    }

    @Test void rejectPreservesDestinationAndRequiresReason() throws Exception {
        UUID changeId = createPendingChange();
        mvc.perform(post(requestPath() + "/" + changeId + "/reject").with(owner())
                        .contentType(MediaType.APPLICATION_JSON).content("{}"))
                .andExpect(status().isUnprocessableEntity());
        mvc.perform(post(requestPath() + "/" + changeId + "/reject").with(owner())
                        .contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\"No comprobado\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.blockedOrders").value(0))
                .andExpect(jsonPath("$.supplier.registeredDestination").value(OLD));
        assertThat(changes.findById(changeId)).get().extracting(SupplierDestinationChange::getDecisionReason).isEqualTo("No comprobado");
    }

    @Test void concurrentApprovalsHaveOneWinnerAndBlockOrdersOnce() throws Exception {
        PaymentOrder old = seedOrder(OrderStatus.PENDING, OLD);
        UUID changeId = createPendingChange();
        ExecutorService pool = Executors.newFixedThreadPool(8);
        try {
            List<Callable<Integer>> tasks = new ArrayList<>();
            for (int i = 0; i < 8; i++) tasks.add(() -> mvc.perform(post(requestPath() + "/" + changeId + "/approve").with(owner()))
                    .andReturn().getResponse().getStatus());
            List<Future<Integer>> results = pool.invokeAll(tasks);
            assertThat(results.stream().map(this::statusOf).toList()).containsExactlyInAnyOrder(200, 409, 409, 409, 409, 409, 409, 409);
            assertThat(orderStatus(old)).isEqualTo("blocked");
            assertThat(jdbc.queryForObject("select count(*) from order_events where order_id = ? and type = 'order_blocked'", Integer.class, old.getId())).isEqualTo(1);
        } finally { pool.shutdownNow(); }
    }

    @Test void requestAfterApprovalUsesNewDestinationAndBlockedOrderCannotBeReviewed() throws Exception {
        PaymentOrder old = seedOrder(OrderStatus.PENDING, OLD);
        UUID changeId = createPendingChange();
        mvc.perform(post(requestPath() + "/" + changeId + "/approve").with(owner())).andExpect(status().isOk());
        mvc.perform(post("/api/orders").with(accountant()).contentType(MediaType.APPLICATION_JSON)
                        .content("{\"supplierId\":\"" + supplier.getId() + "\",\"amount\":\"1500.00\",\"requestedDestination\":\"" + NEW + "\"}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.status").value("pending"));
        mvc.perform(post("/api/orders").with(accountant()).contentType(MediaType.APPLICATION_JSON)
                        .content("{\"supplierId\":\"" + supplier.getId() + "\",\"amount\":\"1500.00\",\"requestedDestination\":\"" + OLD + "\"}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.status").value("blocked"));
        mvc.perform(post("/api/orders/" + old.getId() + "/review").with(owner())).andExpect(status().isConflict());
        verify(gateway, never()).requestReview(org.mockito.ArgumentMatchers.any());
    }

    @Test void requestRejectsOversizedReason() throws Exception {
        mvc.perform(post(requestPath()).with(accountant()).contentType(MediaType.APPLICATION_JSON).content(body(NEW, "x".repeat(256))))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.error.fields[0].field").value("reason"));
    }

    @Test void rejectedSupplierCannotRequestAndForeignChangeIsNotFound() throws Exception {
        supplier.setStatus(SupplierStatus.REJECTED);
        suppliers.save(supplier);
        mvc.perform(post(requestPath()).with(accountant()).contentType(MediaType.APPLICATION_JSON).content(body(NEW, REASON)))
                .andExpect(status().isConflict());
        supplier.setStatus(SupplierStatus.VERIFIED);
        suppliers.save(supplier);
        UUID changeId = createPendingChange();
        Supplier other = suppliers.save(new Supplier(UUID.randomUUID(), "Otro", "SEPOLIA", "USDC", OTHER));
        mvc.perform(post("/api/suppliers/" + other.getId() + "/destination-changes/" + changeId + "/approve").with(owner()))
                .andExpect(status().isNotFound());
    }

    @Test void approvalLeavesOrderAloneWhenReviewHasAlreadyClaimedIt() throws Exception {
        PaymentOrder claimed = seedOrder(OrderStatus.PENDING, OLD);
        jdbc.update("update payment_orders set status = 'review_in_progress' where id = ?", claimed.getId());
        UUID changeId = createPendingChange();
        mvc.perform(post(requestPath() + "/" + changeId + "/approve").with(owner()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.blockedOrders").value(0));
        assertThat(orderStatus(claimed)).isEqualTo("review_in_progress");
        verify(gateway, never()).requestReview(org.mockito.ArgumentMatchers.any());
    }
}
