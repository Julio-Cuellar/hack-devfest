package mx.boveda.backend;

import mx.boveda.backend.support.EmbeddedPostgresConfig;
import org.springframework.boot.SpringApplication;

/**
 * Arranca la API completa con PostgreSQL embebido (sin Docker ni contraseña): ./mvnw spring-boot:test-run
 * Los datos se pierden al detener el proceso. Los tokens y el modo de Tangem se toman del entorno.
 */
public class TestBackendApplication {

    public static void main(String[] args) {
        SpringApplication.from(BackendApplication::main).with(EmbeddedPostgresConfig.class).run(args);
    }
}
