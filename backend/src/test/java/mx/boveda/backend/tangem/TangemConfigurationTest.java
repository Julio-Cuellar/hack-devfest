package mx.boveda.backend.tangem;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.runner.ApplicationContextRunner;

/** El modo de Tangem se valida al arrancar: nada de simular en silencio un adaptador que no existe. */
class TangemConfigurationTest {

    private final ApplicationContextRunner runner = new ApplicationContextRunner()
            .withUserConfiguration(TangemConfiguration.class);

    @Test
    void realModeFailsToStartWithAClearMessage() {
        runner.withPropertyValues("boveda.tangem.mode=real").run(ctx -> {
            assertThat(ctx).hasFailed();
            assertThat(rootMessage(ctx.getStartupFailure())).contains("Adaptador real de Tangem pendiente");
        });
    }

    @Test
    void unknownModeFailsToStart() {
        runner.withPropertyValues("boveda.tangem.mode=quizas").run(ctx -> {
            assertThat(ctx).hasFailed();
            assertThat(rootMessage(ctx.getStartupFailure())).contains("Modo de Tangem desconocido: quizas");
        });
    }

    @Test
    void unavailableAndSimulatedModesCreateTheirGateway() {
        runner.withPropertyValues("boveda.tangem.mode=unavailable").run(ctx ->
                assertThat(ctx.getBean(TangemGateway.class).status().status())
                        .isEqualTo(TangemGateway.Connection.NOT_CONNECTED));
        runner.withPropertyValues("boveda.tangem.mode=simulated").run(ctx ->
                assertThat(ctx.getBean(TangemGateway.class).status().status())
                        .isEqualTo(TangemGateway.Connection.SIMULATED));
    }

    private static String rootMessage(Throwable t) {
        while (t.getCause() != null) {
            t = t.getCause();
        }
        return String.valueOf(t.getMessage());
    }
}
