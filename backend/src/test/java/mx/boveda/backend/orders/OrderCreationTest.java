package mx.boveda.backend.orders;

import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.containsInAnyOrder;
import static org.hamcrest.Matchers.nullValue;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.UUID;
import mx.boveda.backend.support.IntegrationTest;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.http.MediaType;

/** Pruebas 1, 2, 4 y 5 (captura) del plan de Claude-Órdenes. */
@IntegrationTest
class OrderCreationTest extends OrderTestBase {

    @Test
    void matchingDestinationCreatesPendingOrderWithOneEvent() throws Exception {
        mvc.perform(post("/api/orders").with(accountant()).contentType(MediaType.APPLICATION_JSON)
                        .content(createBody(supplier.getId(), "1500.00", REGISTERED)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("pending"))
                .andExpect(jsonPath("$.reason").value(nullValue()))
                .andExpect(jsonPath("$.reviewAttemptId").value(nullValue()))
                .andExpect(jsonPath("$.supplier.id").value(supplier.getId().toString()))
                .andExpect(jsonPath("$.supplier.name").value("Distribuidora Norte"))
                .andExpect(jsonPath("$.amount").value("1500.00"))
                .andExpect(jsonPath("$.network").value("SEPOLIA"))
                .andExpect(jsonPath("$.asset").value("USDC"))
                .andExpect(jsonPath("$.requestedDestination").value(REGISTERED))
                .andExpect(jsonPath("$.registeredDestinationSnapshot").value(REGISTERED))
                .andExpect(jsonPath("$.events[*].type").value(contains("order_created")))
                .andExpect(jsonPath("$.createdAt").isNotEmpty());

        org.assertj.core.api.Assertions.assertThat(orders.count()).isEqualTo(1);
    }

    @Test
    void destinationComparisonIgnoresCase() throws Exception {
        mvc.perform(post("/api/orders").with(accountant()).contentType(MediaType.APPLICATION_JSON)
                        .content(createBody(supplier.getId(), "10", REGISTERED.toLowerCase())))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("pending"))
                .andExpect(jsonPath("$.amount").value("10.00"));
    }

    @Test
    void alteredDestinationCreatesBlockedOrderWithTwoEvents() throws Exception {
        mvc.perform(post("/api/orders").with(accountant()).contentType(MediaType.APPLICATION_JSON)
                        .content(createBody(supplier.getId(), "1500.00", ALTERED)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("blocked"))
                .andExpect(jsonPath("$.reason").value(BLOCKED_REASON))
                .andExpect(jsonPath("$.requestedDestination").value(ALTERED))
                .andExpect(jsonPath("$.registeredDestinationSnapshot").value(REGISTERED))
                .andExpect(jsonPath("$.events[*].type").value(contains("order_created", "order_blocked")))
                .andExpect(jsonPath("$.events[1].reason").value(BLOCKED_REASON));
    }

    @Test
    void unknownSupplierIsNotFound() throws Exception {
        mvc.perform(post("/api/orders").with(accountant()).contentType(MediaType.APPLICATION_JSON)
                        .content(createBody(UUID.randomUUID(), "1500.00", REGISTERED)))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.error.code").value("not_found"));
    }

    @ParameterizedTest
    @ValueSource(strings = {"0", "0.00", "-5", "1.1234567", "abc", "1e3", "", "  "})
    void invalidAmountIsRejectedWithFieldError(String amount) throws Exception {
        mvc.perform(post("/api/orders").with(accountant()).contentType(MediaType.APPLICATION_JSON)
                        .content(createBody(supplier.getId(), amount, REGISTERED)))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.error.code").value("validation_failed"))
                .andExpect(jsonPath("$.error.fields[*].field").value(contains("amount")));
    }

    @ParameterizedTest
    @ValueSource(strings = {"0x123", "7A00000000000000000000000000000000000B01",
            "0xZZ00000000000000000000000000000000000B01", ""})
    void invalidDestinationIsRejectedWithFieldError(String destination) throws Exception {
        mvc.perform(post("/api/orders").with(accountant()).contentType(MediaType.APPLICATION_JSON)
                        .content(createBody(supplier.getId(), "10.00", destination)))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.error.fields[*].field").value(contains("requestedDestination")));
    }

    @Test
    void allInvalidFieldsAreReportedAtOnce() throws Exception {
        mvc.perform(post("/api/orders").with(accountant()).contentType(MediaType.APPLICATION_JSON)
                        .content(createBody(null, "-1", "nope")))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.error.fields[*].field")
                        .value(containsInAnyOrder("supplierId", "amount", "requestedDestination")));
    }

    @Test
    void sevenDecimalsFailsButSixDecimalsIsAccepted() throws Exception {
        mvc.perform(post("/api/orders").with(accountant()).contentType(MediaType.APPLICATION_JSON)
                        .content(createBody(supplier.getId(), "0.123456", REGISTERED)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.amount").value("0.123456"));
    }

    @Test
    void ownerCanCreateMatchingOrder() throws Exception {
        mvc.perform(post("/api/orders").with(owner()).contentType(MediaType.APPLICATION_JSON)
                        .content(createBody(supplier.getId(), "1500.00", REGISTERED)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("pending"))
                .andExpect(jsonPath("$.requestedDestination").value(REGISTERED))
                .andExpect(jsonPath("$.registeredDestinationSnapshot").value(REGISTERED));

        org.assertj.core.api.Assertions.assertThat(orders.count()).isEqualTo(1);
    }

    @Test
    void ownerCreatingAlteredDestinationBlocksWithoutCallingTangem() throws Exception {
        mvc.perform(post("/api/orders").with(owner()).contentType(MediaType.APPLICATION_JSON)
                        .content(createBody(supplier.getId(), "1500.00", ALTERED)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("blocked"))
                .andExpect(jsonPath("$.reason").value(BLOCKED_REASON))
                .andExpect(jsonPath("$.registeredDestinationSnapshot").value(REGISTERED));

        org.assertj.core.api.Assertions.assertThat(orders.count()).isEqualTo(1);
        verifyNoInteractions(gateway);
    }
}
