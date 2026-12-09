package mx.boveda.backend.tangem;

import static org.assertj.core.api.Assertions.assertThat;

import java.math.BigDecimal;
import java.util.UUID;
import mx.boveda.backend.support.IntegrationTest;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.TestPropertySource;

@IntegrationTest
@TestPropertySource(properties = {"boveda.tangem.mode=simulated", "boveda.tangem.operation=read_only"})
class TangemReadOnlyIntegrationTest {
    @Autowired TangemGateway gateway;

    @Test void readOnlySimulationDoesNotClaimRequestCreationAndCountsInvocation() {
        var attempt = UUID.fromString("30000000-0000-4000-8000-000000000003");
        var request = new TangemGateway.ReviewRequest(UUID.fromString("10000000-0000-4000-8000-000000000001"),
                attempt, "SEPOLIA", "USDC", new BigDecimal("5.00"), "0xsynthetic");
        assertThat(gateway.requestReview(request)).isEqualTo(new TangemGateway.ReviewResult.ReadOnly(
                "Consulta de solo lectura aceptada. No se creó ninguna solicitud.", IntegrationMode.SIMULATED));
        assertThat(((SimulatedTangemGateway) gateway).invocations()).isEqualTo(1);
    }
}
