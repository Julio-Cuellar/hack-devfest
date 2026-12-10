package mx.boveda.backend.support;

import io.zonky.test.db.postgres.embedded.EmbeddedPostgres;
import java.io.IOException;
import javax.sql.DataSource;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;

/** PostgreSQL real y embebido (sin Docker). Una sola instancia por ejecución de pruebas. */
@TestConfiguration(proxyBeanMethods = false)
public class EmbeddedPostgresConfig {

    private static final EmbeddedPostgres PG = start();

    private static EmbeddedPostgres start() {
        try {
            return EmbeddedPostgres.builder().start();
        } catch (IOException e) {
            throw new IllegalStateException("No se pudo iniciar PostgreSQL embebido", e);
        }
    }

    @Bean
    @Primary
    DataSource dataSource() {
        return PG.getPostgresDatabase();
    }
}
