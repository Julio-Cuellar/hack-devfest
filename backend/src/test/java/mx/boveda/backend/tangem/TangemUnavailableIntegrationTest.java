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
@TestPropertySource(properties = {"boveda.security.owner-token=tangem-owner-synthetic", "boveda.tangem.mode=unavailable"})
class TangemUnavailableIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired TangemGateway gateway;

    @Test void reportsUnavailableAndFailedResult() throws Exception {
        mvc.perform(get("/api/integration/tangem").header("Authorization", "Bearer tangem-owner-synthetic"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("not_connected"))
                .andExpect(jsonPath("$.label").value("Tangem pendiente de conexión"));
        assertThat(gateway.requestReview(request())).isEqualTo(new TangemGateway.ReviewResult.Failed(
                "Tangem pendiente de conexión", IntegrationMode.REAL));
    }

    private static TangemGateway.ReviewRequest request() {
        return new TangemGateway.ReviewRequest(UUID.fromString("10000000-0000-4000-8000-000000000001"),
                UUID.fromString("20000000-0000-4000-8000-000000000002"), "SEPOLIA", "USDC", new BigDecimal("5.00"), "0xsynthetic");
    }
}
