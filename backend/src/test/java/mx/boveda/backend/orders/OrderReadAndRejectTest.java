package mx.boveda.backend.orders;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.hasSize;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.Instant;
import java.util.UUID;
import mx.boveda.backend.support.IntegrationTest;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;
import org.springframework.http.MediaType;

/** Pruebas 13 (rechazo), 15 (lista) y la lectura de detalle del plan de Claude-Órdenes. */
@IntegrationTest
class OrderReadAndRejectTest extends OrderTestBase {

    // ---- lectura

    @Test
    void detailReturnsOrderWithChronologicalEventsAndSurvivesReload() throws Exception {
        var created = createViaApi(ALTERED);
        UUID id = UUID.fromString(created.get("id").asText());

        mvc.perform(get("/api/orders/" + id).with(accountant()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(id.toString()))
                .andExpect(jsonPath("$.status").value("blocked"))
                .andExpect(jsonPath("$.events[*].type").value(contains("order_created", "order_blocked")));

        assertThat(getOrder(id)).isEqualTo(created);
    }

    @Test
    void detailOfUnknownOrderIsNotFound() throws Exception {
        mvc.perform(get("/api/orders/" + UUID.randomUUID()).with(owner()))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error.code").value("not_found"))
                .andExpect(jsonPath("$.error.message").value("La orden no existe."));
    }

    @Test
    void detailWithMalformedIdIsNotFound() throws Exception {
        mvc.perform(get("/api/orders/no-es-un-uuid").with(owner()))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error.code").value("not_found"));
    }

    @Test
    void listIsNewestFirstAndOmitsEvents() throws Exception {
        PaymentOrder oldest = seed(OrderStatus.PENDING, REGISTERED);
        Thread.sleep(5);
        PaymentOrder middle = seed(OrderStatus.BLOCKED, ALTERED);
        Thread.sleep(5);
        PaymentOrder newest = seed(OrderStatus.PENDING, REGISTERED);

        mvc.perform(get("/api/orders").with(owner()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.items", hasSize(3)))
                .andExpect(jsonPath("$.items[*].id").value(contains(newest.getId().toString(),
                        middle.getId().toString(), oldest.getId().toString())))
                .andExpect(jsonPath("$.items[0].events").doesNotExist())
                .andExpect(jsonPath("$.items[0].supplier.name").value("Distribuidora Norte"))
                .andExpect(jsonPath("$.items[0].amount").value("1500.00"));
    }

    @Test
    void emptyListReturnsEmptyItems() throws Exception {
        mvc.perform(get("/api/orders").with(accountant()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.items", hasSize(0)));
    }

    // ---- rechazo

    @Test
    void ownerRejectsPendingOrder() throws Exception {
        PaymentOrder order = seed(OrderStatus.PENDING, REGISTERED);

        mvc.perform(post("/api/orders/" + order.getId() + "/reject").with(owner())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"reason\":\"El proveedor no confirmó la cuenta por teléfono.\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("rejected"))
                .andExpect(jsonPath("$.reason").value("El proveedor no confirmó la cuenta por teléfono."))
                .andExpect(jsonPath("$.events[*].type").value(contains("order_created", "order_rejected")))
                .andExpect(jsonPath("$.events[1].reason").value("El proveedor no confirmó la cuenta por teléfono."));

        assertThat(statusInDb(order.getId())).isEqualTo("rejected");
    }

    @ParameterizedTest
    @EnumSource(value = OrderStatus.class, names = {"BLOCKED", "REVIEW_REQUESTED", "REVIEW_IN_PROGRESS",
            "REVIEW_UNCONFIRMED", "REJECTED"})
    void rejectOutsidePendingIsConflictWithCurrentOrder(OrderStatus current) throws Exception {
        PaymentOrder order = seed(current, REGISTERED);

        mvc.perform(post("/api/orders/" + order.getId() + "/reject").with(owner())
                        .contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\"No\"}"))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.error.code").value("invalid_state"))
                .andExpect(jsonPath("$.error.message").value("Solo se puede rechazar una orden pendiente."))
                .andExpect(jsonPath("$.order.status").value(current.value()));

        assertThat(statusInDb(order.getId())).isEqualTo(current.value());
        assertThat(countEvents(order.getId(), "order_rejected")).isZero();
    }

    @ParameterizedTest
    @org.junit.jupiter.params.provider.ValueSource(strings = {"{\"reason\":\"\"}", "{\"reason\":\"   \"}", "{}"})
    void rejectWithoutReasonIsUnprocessable(String body) throws Exception {
        PaymentOrder order = seed(OrderStatus.PENDING, REGISTERED);

        mvc.perform(post("/api/orders/" + order.getId() + "/reject").with(owner())
                        .contentType(MediaType.APPLICATION_JSON).content(body))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.error.code").value("validation_failed"))
                .andExpect(jsonPath("$.error.fields[*].field").value(contains("reason")));

        assertThat(statusInDb(order.getId())).isEqualTo("pending");
    }

    @Test
    void rejectWithTooLongReasonIsUnprocessable() throws Exception {
        PaymentOrder order = seed(OrderStatus.PENDING, REGISTERED);

        mvc.perform(post("/api/orders/" + order.getId() + "/reject").with(owner())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"reason\":\"" + "x".repeat(256) + "\"}"))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.error.fields[0].field").value("reason"));
    }

    @Test
    void rejectUnknownOrderIsNotFound() throws Exception {
        mvc.perform(post("/api/orders/" + UUID.randomUUID() + "/reject").with(owner())
                        .contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\"No\"}"))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error.code").value("not_found"))
                .andExpect(jsonPath("$.order").doesNotExist());
    }

    @Test
    void accountantCannotReject() throws Exception {
        PaymentOrder order = seed(OrderStatus.PENDING, REGISTERED);

        mvc.perform(post("/api/orders/" + order.getId() + "/reject").with(accountant())
                        .contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\"No\"}"))
                .andExpect(status().isForbidden());

        assertThat(statusInDb(order.getId())).isEqualTo("pending");
        verifyNoInteractions(gateway);
    }

    @Test
    void updatedAtMovesForwardOnReject() throws Exception {
        PaymentOrder order = seed(OrderStatus.PENDING, REGISTERED);
        Instant before = order.getUpdatedAt();
        Thread.sleep(5);

        mvc.perform(post("/api/orders/" + order.getId() + "/reject").with(owner())
                        .contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\"No\"}"))
                .andExpect(status().isOk());

        assertThat(orders.findById(order.getId()).orElseThrow().getUpdatedAt()).isAfter(before);
    }
}
