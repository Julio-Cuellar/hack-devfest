package mx.boveda.backend.tangem;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.math.BigDecimal;
import java.util.UUID;
import mx.boveda.backend.support.IntegrationTest;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;

@IntegrationTest
@TestPropertySource(properties = {"boveda.security.owner-token=tangem-owner-synthetic", "boveda.tangem.mode=simulated",
        "boveda.tangem.operation=review_request"})
class TangemSimulatedIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired TangemGateway gateway;

    @Test void simulatedReviewIsDeterministicAndCounted() throws Exception {
        mvc.perform(get("/api/integration/tangem").header("Authorization", "Bearer tangem-owner-synthetic"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("simulated"))
                .andExpect(jsonPath("$.label").value("Simulación"));
        var request = request();
        assertThat(gateway.requestReview(request)).isEqualTo(new TangemGateway.ReviewResult.Confirmed(
                "sim-" + request.attemptId(), IntegrationMode.SIMULATED));
        assertThat(((SimulatedTangemGateway) gateway).invocations()).isEqualTo(1);
    }

    private static TangemGateway.ReviewRequest request() {
        return new TangemGateway.ReviewRequest(UUID.fromString("10000000-0000-4000-8000-000000000001"),
                UUID.fromString("20000000-0000-4000-8000-000000000002"), "SEPOLIA", "USDC", new BigDecimal("5.00"), "0xsynthetic");
    }
}
