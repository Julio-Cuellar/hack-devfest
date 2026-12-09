package mx.boveda.backend.advisor;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import org.junit.jupiter.api.Test;

class UnavailableAdvisorGatewayTest {
    private final UnavailableAdvisorGateway gateway = new UnavailableAdvisorGateway();

    @Test void reportsPendingConnection() {
        assertThat(gateway.status()).isEqualTo(new AdvisorStatus("not_connected", false,
                "Asesor pendiente de conexión"));
    }

    @Test void adviseReturnsAdvisorUnavailableError() {
        assertThatThrownBy(() -> gateway.advise(new AdvisorRequest(null, null, null)))
                .isInstanceOfSatisfying(AdvisorNotConnectedException.class, error -> {
                    assertThat(error.getMessage()).isEqualTo("Asesor pendiente de conexión");
                });
    }
}
