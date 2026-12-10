package mx.boveda.backend.tenancy;

import static org.hamcrest.Matchers.containsString;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.Set;
import java.util.UUID;
import mx.boveda.backend.auth.AppUserRepository;
import mx.boveda.backend.auth.AuthSessionRepository;
import mx.boveda.backend.orders.OrderEvent;
import mx.boveda.backend.orders.OrderEventRepository;
import mx.boveda.backend.orders.EventType;
import mx.boveda.backend.orders.OrderStatus;
import mx.boveda.backend.orders.PaymentOrder;
import mx.boveda.backend.orders.PaymentOrderRepository;
import mx.boveda.backend.security.Role;
import mx.boveda.backend.support.IntegrationTest;
import mx.boveda.backend.support.TenantFixtures;
import mx.boveda.backend.tangem.TangemGateway;
import mx.boveda.backend.suppliers.Supplier;
import mx.boveda.backend.suppliers.SupplierDestinationChange;
import mx.boveda.backend.suppliers.SupplierDestinationChangeRepository;
import mx.boveda.backend.suppliers.SupplierEvent;
import mx.boveda.backend.suppliers.SupplierEventRepository;
import mx.boveda.backend.suppliers.SupplierEventType;
import mx.boveda.backend.suppliers.SupplierRepository;
import mx.boveda.backend.suppliers.SupplierStatus;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.web.servlet.MockMvc;

@IntegrationTest
class TenantDataIsolationIntegrationTest {
    private static final String ADDRESS = "0x5aAeb6053F3E94C9b9A09f33669435E7Ef1BeAed";
    private static final String OTHER_ADDRESS = "0xfB6916095ca1df60bB79Ce92cE3Ea74c37c5d359";

    @Autowired MockMvc mvc;
    @Autowired JdbcTemplate jdbc;
    @Autowired AppUserRepository users;
    @Autowired AuthSessionRepository sessions;
    @Autowired OrganizationRepository organizations;
    @Autowired SupplierRepository suppliers;
    @Autowired SupplierEventRepository supplierEvents;
    @Autowired SupplierDestinationChangeRepository changes;
    @Autowired PaymentOrderRepository orders;
    @Autowired OrderEventRepository orderEvents;
    @org.springframework.test.context.bean.override.mockito.MockitoBean TangemGateway gateway;

    private UUID orgA;
    private UUID orgB;
    private String ownerA;
    private String accountantA;
    private String accountantB;
    private Supplier supplierA;
    private Supplier supplierB;
    private PaymentOrder orderA;
    private SupplierDestinationChange changeA;

    @BeforeEach void cleanBefore() { clean(); prepareTenants(); }
    @AfterEach void cleanAfter() { clean(); }

    private void clean() {
        jdbc.update("delete from order_events");
        jdbc.update("delete from payment_orders");
        jdbc.update("delete from supplier_events");
        jdbc.update("delete from supplier_destination_changes");
        jdbc.update("delete from suppliers");
        jdbc.update("delete from team_invitations");
        jdbc.update("delete from auth_sessions");
        jdbc.update("delete from app_users");
        jdbc.update("delete from organizations");
    }

    private void prepareTenants() {
        orgA = UUID.randomUUID();
        orgB = UUID.randomUUID();
        organizations.save(new Organization(orgA, "Empresa A"));
        organizations.save(new Organization(orgB, "Empresa B"));
        ownerA = tenant(orgA, Role.OWNER, Permission.all(), "owner-a@empresa.mx");
        accountantA = tenant(orgA, Role.ACCOUNTANT, Permission.all(), "accountant-a@empresa.mx");
        accountantB = tenant(orgB, Role.ACCOUNTANT, Permission.all(), "accountant-b@empresa.mx");
        supplierA = suppliers.save(new Supplier(UUID.randomUUID(), orgA, "Empresa A", "EVM", "USDC", ADDRESS,
                SupplierStatus.VERIFIED));
        supplierB = suppliers.save(new Supplier(UUID.randomUUID(), orgB, "Empresa B", "EVM", "USDC", ADDRESS,
                SupplierStatus.VERIFIED));
        supplierEvents.save(new SupplierEvent(supplierA, SupplierEventType.SUPPLIER_CREATED, null, null));
        orderA = orders.save(new PaymentOrder(supplierA, new java.math.BigDecimal("25.00"), ADDRESS,
                OrderStatus.PENDING, null));
        orderEvents.save(new OrderEvent(orderA, EventType.ORDER_CREATED, null, null, null));
        changeA = changes.save(new SupplierDestinationChange(supplierA, OTHER_ADDRESS, "Actualización"));
    }

    private String tenant(UUID organizationId, Role role, Set<Permission> grants, String email) {
        // Correo único por llamada: una prueba puede abrir varias sesiones del mismo actor.
        String unique = email.replace("@", "+" + UUID.randomUUID().toString().substring(0, 8) + "@");
        return TenantFixtures.bearer(users, sessions, organizationId, role, grants, unique);
    }

    @Test void anotherOrganizationCannotListOrReadSuppliersOrdersOrTheirHistory() throws Exception {
        mvc.perform(get("/api/suppliers").header("Authorization", accountantB))
                .andExpect(status().isOk()).andExpect(jsonPath("$.items.length()").value(1))
                .andExpect(jsonPath("$.items[0].name").value("Empresa B"));
        mvc.perform(get("/api/suppliers/" + supplierA.getId()).header("Authorization", accountantB))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.error.message").value("Proveedor no encontrado."));
        mvc.perform(get("/api/orders").header("Authorization", accountantB))
                .andExpect(status().isOk()).andExpect(jsonPath("$.items.length()").value(0));
        mvc.perform(get("/api/orders/" + orderA.getId()).header("Authorization", accountantB))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.error.message").value("La orden no existe."));
    }

    @Test void crossTenantOrderCreationAndDestinationChangeAreNotFound() throws Exception {
        mvc.perform(post("/api/orders").header("Authorization", accountantB).contentType(MediaType.APPLICATION_JSON)
                        .content(orderBody(supplierA.getId())))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.error.message").value("Proveedor no encontrado."));
        mvc.perform(post("/api/suppliers/" + supplierA.getId() + "/destination-changes")
                        .header("Authorization", accountantB).contentType(MediaType.APPLICATION_JSON)
                        .content("{\"newDestination\":\"" + OTHER_ADDRESS + "\",\"reason\":\"Cambio\"}"))
                .andExpect(status().isNotFound());
        mvc.perform(post("/api/suppliers/" + supplierA.getId() + "/destination-changes/" + changeA.getId() + "/approve")
                        .header("Authorization", ownerB()))
                .andExpect(status().isNotFound());
    }

    @Test void crossTenantOrderActionsAndDestinationChangeDecisionAreNotFound() throws Exception {
        mvc.perform(post("/api/suppliers/" + supplierA.getId() + "/verify").header("Authorization", ownerB()))
                .andExpect(status().isNotFound());
        mvc.perform(post("/api/suppliers/" + supplierA.getId() + "/reject").header("Authorization", ownerB())
                        .contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\"No autorizado\"}"))
                .andExpect(status().isNotFound());
        mvc.perform(post("/api/orders/" + orderA.getId() + "/reject").header("Authorization", ownerB())
                        .contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\"No autorizado\"}"))
                .andExpect(status().isNotFound());
        mvc.perform(post("/api/orders/" + orderA.getId() + "/review").header("Authorization", ownerB()))
                .andExpect(status().isNotFound());
        mvc.perform(post("/api/suppliers/" + supplierA.getId() + "/destination-changes/" + changeA.getId() + "/reject")
                        .header("Authorization", ownerB()).contentType(MediaType.APPLICATION_JSON)
                        .content("{\"reason\":\"No autorizado\"}"))
                .andExpect(status().isNotFound());
    }

    @Test void blockedOrderInItsOwnOrganizationNeverCallsTangem() throws Exception {
        PaymentOrder blocked = orders.save(new PaymentOrder(supplierA, new java.math.BigDecimal("25.00"), OTHER_ADDRESS,
                OrderStatus.BLOCKED, "El destino no coincide."));

        mvc.perform(post("/api/orders/" + blocked.getId() + "/review").header("Authorization", ownerA))
                .andExpect(status().isConflict());

        org.mockito.Mockito.verifyNoInteractions(gateway);
    }

    @Test void accountantWithOrdersCreatePermissionCanCreateWithinItsOrganization() throws Exception {
        String allowed = tenant(orgB, Role.ACCOUNTANT, Set.of(Permission.ORDERS_CREATE), "allowed@empresa.mx");
        mvc.perform(post("/api/orders").header("Authorization", allowed).contentType(MediaType.APPLICATION_JSON)
                        .content(orderBody(supplierB.getId())))
                .andExpect(status().isCreated());
    }

    private String ownerB() { return tenant(orgB, Role.OWNER, Permission.all(), "owner-b@empresa.mx"); }

    @Test void supplierNameIsUniqueWithinOrganizationOnly() throws Exception {
        String body = "{\"name\":\"Mismo nombre\",\"network\":\"EVM\",\"asset\":\"USDC\",\"registeredDestination\":\"" + ADDRESS + "\"}";
        mvc.perform(post("/api/suppliers").header("Authorization", accountantA).contentType(MediaType.APPLICATION_JSON).content(body))
                .andExpect(status().isCreated());
        mvc.perform(post("/api/suppliers").header("Authorization", accountantB).contentType(MediaType.APPLICATION_JSON).content(body))
                .andExpect(status().isCreated());
        mvc.perform(post("/api/suppliers").header("Authorization", accountantA).contentType(MediaType.APPLICATION_JSON).content(body))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.error.message").value(containsString("inválidos")));
    }

    @Test void permissionsAreCheckedFromTenantAndOwnerAlwaysPasses() throws Exception {
        String noOrdersCreate = tenant(orgB, Role.ACCOUNTANT, Set.of(Permission.SUPPLIERS_READ), "limited@empresa.mx");
        mvc.perform(post("/api/orders").header("Authorization", noOrdersCreate).contentType(MediaType.APPLICATION_JSON)
                        .content(orderBody(supplierB.getId())))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.error.message").value("No tienes permiso para esta acción."));
        mvc.perform(get("/api/suppliers").header("Authorization", tenant(orgB, Role.ACCOUNTANT,
                        Set.of(Permission.ORDERS_READ), "no-suppliers@empresa.mx")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.error.message").value("No tienes permiso para esta acción."));
        mvc.perform(get("/api/suppliers").header("Authorization", ownerA))
                .andExpect(status().isOk()).andExpect(jsonPath("$.items.length()").value(1));
    }

    private static String orderBody(UUID supplierId) {
        return "{\"supplierId\":\"" + supplierId + "\",\"amount\":\"1.00\",\"requestedDestination\":\"" + ADDRESS + "\"}";
    }
}
