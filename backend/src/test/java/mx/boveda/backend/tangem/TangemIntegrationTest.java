package mx.boveda.backend.tangem;

import static org.assertj.core.api.Assertions.assertThat;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.runner.ApplicationContextRunner;

class TangemIntegrationTest {
    @Test void realAndUnknownModesFailStartupWithClearMessage() {
        for (String mode : new String[]{"real", "typo"}) {
            new ApplicationContextRunner().withUserConfiguration(TangemConfiguration.class)
                    .withPropertyValues("boveda.tangem.mode=" + mode)
                    .run(context -> {
                        assertThat(context).hasFailed();
                        String message = mode.equals("real") ? "Adaptador real de Tangem pendiente: confirmar operación, wallet y red con la mesa técnica" : "Modo de Tangem desconocido: typo";
                        assertThat(context.getStartupFailure()).hasStackTraceContaining(message);
                    });
        }
    }
}
