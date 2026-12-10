package mx.boveda.backend.advisor;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.runner.ApplicationContextRunner;

class AdvisorConfigurationTest {
    private final ApplicationContextRunner runner = new ApplicationContextRunner()
            .withUserConfiguration(AdvisorConfiguration.class);

    @Test void selectsUnavailableGatewayByDefault() {
        runner.run(ctx -> assertThat(ctx).hasSingleBean(UnavailableAdvisorGateway.class));
    }

    @Test void selectsLocalGateway() {
        runner.withPropertyValues("boveda.advisor.mode=local")
                .run(ctx -> assertThat(ctx).hasSingleBean(LocalAdvisorGateway.class));
    }

    @Test void n8nModeRequiresSecretWithoutEchoingIt() {
        runner.withPropertyValues("boveda.advisor.mode=n8n", "boveda.advisor.n8n.url=http://localhost:5678")
                .run(ctx -> {
                    assertThat(ctx).hasFailed();
                    assertThat(rootMessage(ctx.getStartupFailure())).contains("boveda.advisor.n8n.secret")
                            .doesNotContain("secret-value");
                });
    }

    @Test void n8nModeCreatesGatewayWhenSecretIsConfigured() {
        runner.withPropertyValues("boveda.advisor.mode=n8n", "boveda.advisor.n8n.secret=secret-value")
                .run(ctx -> assertThat(ctx).hasSingleBean(N8nAdvisorGateway.class));
    }

    @Test void rejectsUnknownModeWithClearMessage() {
        runner.withPropertyValues("boveda.advisor.mode=wrong")
                .run(ctx -> assertThat(rootMessage(ctx.getStartupFailure()))
                        .contains("Modo de asesor desconocido: wrong"));
    }

    private static String rootMessage(Throwable t) {
        while (t.getCause() != null) t = t.getCause();
        return String.valueOf(t.getMessage());
    }
}
