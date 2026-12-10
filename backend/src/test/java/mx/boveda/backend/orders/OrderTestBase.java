package mx.boveda.backend.orders;

import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.user;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.util.UUID;
import mx.boveda.backend.suppliers.Supplier;
import mx.boveda.backend.suppliers.SupplierRepository;
import mx.boveda.backend.tangem.TangemGateway;
import org.junit.jupiter.api.BeforeEach;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.RequestPostProcessor;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;

/**
 * Utilidades comunes de las pruebas de órdenes. Las clases concretas llevan @IntegrationTest.
 * Cada prueba parte de tablas vacías y de un proveedor fresco con destino registrado conocido.
 */
abstract class OrderTestBase {

    protected static final String REGISTERED = "0x7A00000000000000000000000000000000000B01";
    protected static final String ALTERED = "0x7A00000000000000000000000000000000000BAD";
    protected static final String BLOCKED_REASON =
            "El destino solicitado no coincide con el destino registrado del proveedor.";

    @Autowired protected MockMvc mvc;
    @Autowired protected ObjectMapper json;
    @Autowired protected JdbcTemplate jdbc;
    @Autowired protected SupplierRepository suppliers;
    @Autowired protected PaymentOrderRepository orders;
    @Autowired protected OrderEventRepository events;

    @MockitoBean protected TangemGateway gateway;

    protected Supplier supplier;

    @BeforeEach
    void cleanTables() {
        jdbc.update("delete from order_events");
        jdbc.update("delete from payment_orders");
        jdbc.update("delete from suppliers");
        supplier = suppliers.save(new Supplier(UUID.randomUUID(), "Distribuidora Norte", "SEPOLIA", "USDC",
                REGISTERED));
    }

    /** Autenticación de prueba con el mismo contexto de organización que pone el filtro real (organización demo). */
    private static RequestPostProcessor as(String name, mx.boveda.backend.security.Role role) {
        var auth = new org.springframework.security.authentication.UsernamePasswordAuthenticationToken(name, null,
                java.util.List.of(new org.springframework.security.core.authority.SimpleGrantedAuthority(role.authority())));
        auth.setDetails(mx.boveda.backend.security.TenantContext.demo(role));
        return org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.authentication(auth);
    }

    protected static RequestPostProcessor owner() {
        return as("dueno-prueba", mx.boveda.backend.security.Role.OWNER);
    }

    protected static RequestPostProcessor accountant() {
        return as("contador-prueba", mx.boveda.backend.security.Role.ACCOUNTANT);
    }

    protected String createBody(Object supplierId, String amount, String destination) {
        return "{\"supplierId\":" + quote(supplierId) + ",\"amount\":" + quote(amount)
                + ",\"requestedDestination\":" + quote(destination) + "}";
    }

    private static String quote(Object v) {
        return v == null ? "null" : "\"" + v + "\"";
    }

    /** Crea una orden por la API (como contador) y devuelve el JSON de la respuesta 201. */
    protected JsonNode createViaApi(String destination) throws Exception {
        String body = mvc.perform(post("/api/orders").with(accountant()).contentType(MediaType.APPLICATION_JSON)
                        .content(createBody(supplier.getId(), "1500.00", destination)))
                .andReturn().getResponse().getContentAsString();
        return json.readTree(body);
    }

    /** Inserta directamente una orden con su evento order_created en el estado indicado. */
    protected PaymentOrder seed(OrderStatus status, String destination) {
        PaymentOrder o = orders.save(new PaymentOrder(supplier, new BigDecimal("1500.00"), destination, status, null));
        events.save(new OrderEvent(o, EventType.ORDER_CREATED, null, null, null));
        return o;
    }

    protected JsonNode getOrder(UUID id) throws Exception {
        String body = mvc.perform(get("/api/orders/" + id).with(owner()))
                .andReturn().getResponse().getContentAsString();
        return json.readTree(body);
    }

    protected int countEvents(UUID orderId, String type) {
        return jdbc.queryForObject("select count(*) from order_events where order_id = ? and type = ?",
                Integer.class, orderId, type);
    }

    protected String statusInDb(UUID orderId) {
        return jdbc.queryForObject("select status from payment_orders where id = ?", String.class, orderId);
    }
}
