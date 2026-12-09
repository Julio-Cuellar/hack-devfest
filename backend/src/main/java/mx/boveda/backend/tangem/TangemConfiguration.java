package mx.boveda.backend.tangem;

import org.springframework.beans.factory.BeanCreationException;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class TangemConfiguration {
    static final String REAL_NOT_READY = "Adaptador real de Tangem pendiente: confirmar operación, wallet y red con la mesa técnica";

    @Bean
    TangemGateway tangemGateway(@Value("${boveda.tangem.mode:unavailable}") String mode,
                               @Value("${boveda.tangem.operation:review_request}") String operation,
                               @Value("${boveda.tangem.network:SEPOLIA}") String network) {
        return switch (mode) {
            case "unavailable" -> new UnavailableTangemGateway();
            case "simulated" -> new SimulatedTangemGateway(operation, network);
            case "real" -> throw new BeanCreationException(REAL_NOT_READY);
            default -> throw new BeanCreationException("Modo de Tangem desconocido: " + mode);
        };
    }
}
