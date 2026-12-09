package mx.boveda.backend.orders;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.not;
import static org.hamcrest.Matchers.containsString;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.fasterxml.jackson.databind.JsonNode;
import java.math.BigDecimal;
import java.util.UUID;
import mx.boveda.backend.support.IntegrationTest;
import mx.boveda.backend.tangem.IntegrationMode;
import mx.boveda.backend.tangem.TangemGateway.Connection;
import mx.boveda.backend.tangem.TangemGateway.IntegrationStatus;
import mx.boveda.backend.tangem.TangemGateway.ReviewRequest;
import mx.boveda.backend.tangem.TangemGateway.ReviewResult;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;
import org.mockito.ArgumentCaptor;

/** Pruebas 3, 5, 6, 7, 8, 9, 10, 12 y 16 (revisión) del plan de Claude-Órdenes. */
@IntegrationTest
class OrderReviewTest extends OrderTestBase {

    private void gatewayConnected(Connection connection) {
        when(gateway.status()).thenReturn(new IntegrationStatus(connection, "x", "review_request", "SEPOLIA"));
    }

    private org.springframework.test.web.servlet.ResultActions review(UUID id) throws Exception {
        return mvc.perform(post("/api/orders/" + id + "/review").with(owner()));
    }

    // ---- 3: orden A

    @Test
    void reviewOfBlockedOrderIsConflictAndNeverTouchesTheGateway() throws Exception {
        JsonNode blocked = createViaApi(ALTERED);
        UUID id = UUID.fromString(blocked.get("id").asText());

        review(id)
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.error.code").value("invalid_state"))
                .andExpect(jsonPath("$.order.status").value("blocked"))
                .andExpect(jsonPath("$.order.reason").value(BLOCKED_REASON));

        verifyNoInteractions(gateway);
        assertThat(statusInDb(id)).isEqualTo("blocked");
        assertThat(countEvents(id, "review_started")).isZero();
    }

    // ---- 5: permisos

    @Test
    void accountantCannotRequestReview() throws Exception {
        PaymentOrder order = seed(OrderStatus.PENDING, REGISTERED);

        mvc.perform(post("/api/orders/" + order.getId() + "/review").with(accountant()))
                .andExpect(status().isForbidden());

        assertThat(statusInDb(order.getId())).isEqualTo("pending");
        verifyNoInteractions(gateway);
    }

    // ---- 6 y 7: confirmado y simulación

    @Test
    void confirmedReviewMovesToReviewRequestedWithReferenceAndMode() throws Exception {
        PaymentOrder order = seed(OrderStatus.PENDING, REGISTERED);
        gatewayConnected(Connection.CONNECTED);
        when(gateway.requestReview(any())).thenReturn(new ReviewResult.Confirmed("REF-123", IntegrationMode.REAL));

        review(order.getId())
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.outcome").value("confirmed"))
                .andExpect(jsonPath("$.result").doesNotExist())
                .andExpect(jsonPath("$.integration.mode").value("real"))
                .andExpect(jsonPath("$.integration.label").value("Tangem conectado"))
                .andExpect(jsonPath("$.order.status").value("review_requested"))
                .andExpect(jsonPath("$.order.reviewAttemptId").isNotEmpty())
                .andExpect(jsonPath("$.order.events[*].type")
                        .value(contains("order_created", "review_started", "review_requested")))
                .andExpect(jsonPath("$.order.events[2].integrationReference").value("REF-123"))
                .andExpect(jsonPath("$.order.events[2].integrationMode").value("real"));

        ArgumentCaptor<ReviewRequest> sent = ArgumentCaptor.forClass(ReviewRequest.class);
        verify(gateway).requestReview(sent.capture());
        assertThat(sent.getValue().orderId()).isEqualTo(order.getId());
        assertThat(sent.getValue().destination()).isEqualTo(REGISTERED);
        assertThat(sent.getValue().network()).isEqualTo("SEPOLIA");
        assertThat(sent.getValue().asset()).isEqualTo("USDC");
        assertThat(sent.getValue().amount()).isEqualByComparingTo(new BigDecimal("1500"));
        assertThat(sent.getValue().attemptId()).isNotNull();
    }

    @Test
    void simulatedResultIsLabelledAsSimulation() throws Exception {
        PaymentOrder order = seed(OrderStatus.PENDING, REGISTERED);
        gatewayConnected(Connection.SIMULATED);
        when(gateway.requestReview(any())).thenReturn(new ReviewResult.Confirmed("SIM-1", IntegrationMode.SIMULATED));

        review(order.getId())
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.outcome").value("confirmed"))
                .andExpect(jsonPath("$.integration.mode").value("simulated"))
                .andExpect(jsonPath("$.integration.label").value("Simulación"))
                .andExpect(jsonPath("$.order.events[2].integrationMode").value("simulated"));
    }

    // ---- 8: solo lectura

    @Test
    void readOnlyResultKeepsOrderPendingAndNeverRecordsReviewRequested() throws Exception {
        PaymentOrder order = seed(OrderStatus.PENDING, REGISTERED);
        gatewayConnected(Connection.CONNECTED);
        when(gateway.requestReview(any()))
                .thenReturn(new ReviewResult.ReadOnly("Consulta aceptada por Tangem", IntegrationMode.REAL));

        review(order.getId())
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.outcome").value("read_only"))
                .andExpect(jsonPath("$.result").value("Consulta aceptada por Tangem"))
                .andExpect(jsonPath("$.order.status").value("pending"))
                .andExpect(jsonPath("$.order.events[*].type")
                        .value(contains("order_created", "review_started", "review_read_only")))
                .andExpect(jsonPath("$.order.events[2].reason").value("Consulta aceptada por Tangem"))
                .andExpect(jsonPath("$.order.events[2].integrationMode").value("real"));

        assertThat(countEvents(order.getId(), "review_requested")).isZero();
    }

    // ---- 9: fallo, incierto, excepción

    @Test
    void confirmedFailureReturnsOrderToPendingWithFailedEvent() throws Exception {
        PaymentOrder order = seed(OrderStatus.PENDING, REGISTERED);
        gatewayConnected(Connection.CONNECTED);
        when(gateway.requestReview(any())).thenReturn(new ReviewResult.Failed("Tangem rechazó la operación", IntegrationMode.REAL));

        review(order.getId())
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.outcome").value("failed"))
                .andExpect(jsonPath("$.result").value("Tangem rechazó la operación"))
                .andExpect(jsonPath("$.order.status").value("pending"))
                .andExpect(jsonPath("$.order.events[*].type")
                        .value(contains("order_created", "review_started", "review_failed")));
    }

    @Test
    void uncertainResultMovesToReviewUnconfirmed() throws Exception {
        PaymentOrder order = seed(OrderStatus.PENDING, REGISTERED);
        gatewayConnected(Connection.CONNECTED);
        when(gateway.requestReview(any())).thenReturn(new ReviewResult.Uncertain("Tiempo de espera agotado", IntegrationMode.REAL));

        review(order.getId())
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.outcome").value("uncertain"))
                .andExpect(jsonPath("$.result").value("Tiempo de espera agotado"))
                .andExpect(jsonPath("$.order.status").value("review_unconfirmed"))
                .andExpect(jsonPath("$.order.events[*].type")
                        .value(contains("order_created", "review_started", "review_unconfirmed")));
    }

    @Test
    void unexpectedGatewayExceptionIsTreatedAsUncertainWithoutLeakingDetails() throws Exception {
        PaymentOrder order = seed(OrderStatus.PENDING, REGISTERED);
        gatewayConnected(Connection.SIMULATED);
        when(gateway.requestReview(any())).thenThrow(new IllegalStateException("secreto-interno-xyz"));

        review(order.getId())
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.outcome").value("uncertain"))
                .andExpect(jsonPath("$.result").value(not(containsString("secreto-interno-xyz"))))
                .andExpect(jsonPath("$.integration.mode").value("simulated"))
                .andExpect(jsonPath("$.order.status").value("review_unconfirmed"))
                .andExpect(jsonPath("$.order.events[2].type").value("review_unconfirmed"));
    }

    // ---- 10: sin conexión

    @Test
    void notConnectedReturns503KeepsOrderPendingAndPersistsUnavailableEvent() throws Exception {
        PaymentOrder order = seed(OrderStatus.PENDING, REGISTERED);
        gatewayConnected(Connection.NOT_CONNECTED);

        review(order.getId())
                .andExpect(status().isServiceUnavailable())
                .andExpect(jsonPath("$.error.code").value("tangem_not_connected"))
                .andExpect(jsonPath("$.error.message").value("Tangem pendiente de conexión"))
                .andExpect(jsonPath("$.order.status").value("pending"));

        verify(gateway, never()).requestReview(any());
        assertThat(statusInDb(order.getId())).isEqualTo("pending");
        assertThat(countEvents(order.getId(), "review_unavailable")).isEqualTo(1);
        assertThat(countEvents(order.getId(), "review_started")).isZero();
    }

    // ---- otros estados

    @ParameterizedTest
    @EnumSource(value = OrderStatus.class, names = {"REVIEW_REQUESTED", "REVIEW_UNCONFIRMED", "REJECTED"})
    void reviewOutsidePendingIsConflict(OrderStatus current) throws Exception {
        PaymentOrder order = seed(current, REGISTERED);

        review(order.getId())
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.error.code").value("invalid_state"))
                .andExpect(jsonPath("$.order.status").value(current.value()));

        verifyNoInteractions(gateway);
    }

    @Test
    void reviewWhileInProgressIsConflictWithInProgressMessage() throws Exception {
        PaymentOrder order = seed(OrderStatus.REVIEW_IN_PROGRESS, REGISTERED);

        review(order.getId())
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.error.message").value("Ya hay una solicitud en curso para esta orden."))
                .andExpect(jsonPath("$.order.status").value("review_in_progress"));

        verifyNoInteractions(gateway);
    }

    @Test
    void reviewOfUnknownOrderIsNotFound() throws Exception {
        review(UUID.randomUUID())
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error.code").value("not_found"));

        verifyNoInteractions(gateway);
    }

    // ---- 12: reload

    @Test
    void stateAndEventsSurviveReloadAfterReview() throws Exception {
        PaymentOrder order = seed(OrderStatus.PENDING, REGISTERED);
        gatewayConnected(Connection.CONNECTED);
        when(gateway.requestReview(any())).thenReturn(new ReviewResult.Confirmed("REF-9", IntegrationMode.REAL));

        String body = review(order.getId()).andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
        JsonNode fromReview = json.readTree(body).get("order");

        mvc.perform(get("/api/orders/" + order.getId()).with(accountant()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("review_requested"))
                .andExpect(jsonPath("$.events[*].type")
                        .value(contains("order_created", "review_started", "review_requested")));

        assertThat(getOrder(order.getId())).isEqualTo(fromReview);
    }

    // ---- 16: revalidación

    @Test
    void revalidationBlocksOrderWhoseSnapshotNoLongerMatchesAndSkipsTheGateway() throws Exception {
        PaymentOrder order = seed(OrderStatus.PENDING, REGISTERED);
        jdbc.update("update payment_orders set requested_destination = ? where id = ?", ALTERED, order.getId());

        review(order.getId())
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.error.code").value("invalid_state"))
                .andExpect(jsonPath("$.order.status").value("blocked"))
                .andExpect(jsonPath("$.order.reason").value(BLOCKED_REASON));

        verifyNoInteractions(gateway);
        assertThat(statusInDb(order.getId())).isEqualTo("blocked");
        assertThat(countEvents(order.getId(), "order_blocked")).isEqualTo(1);
        assertThat(countEvents(order.getId(), "review_started")).isZero();
    }
}
