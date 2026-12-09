package mx.boveda.backend.advisor;

import java.time.Duration;
import org.springframework.beans.factory.BeanCreationException;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.boot.convert.DurationStyle;

@Configuration
public class AdvisorConfiguration {
    @Bean AdvisorGateway advisorGateway(
            @Value("${boveda.advisor.mode:unavailable}") String mode,
            @Value("${boveda.advisor.url:http://127.0.0.1:8091}") String url,
            @Value("${boveda.advisor.timeout:30s}") String timeout) {
        return switch (mode) {
            case "unavailable" -> new UnavailableAdvisorGateway();
            case "local" -> new LocalAdvisorGateway(url, DurationStyle.detectAndParse(timeout));
            default -> throw new BeanCreationException("Modo de asesor desconocido: " + mode);
        };
    }
}
