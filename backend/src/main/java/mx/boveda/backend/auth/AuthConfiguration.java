package mx.boveda.backend.auth;

import java.time.Clock;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;

/** Beans compartidos por el servicio de autenticación y por el filtro de seguridad. */
@Configuration
public class AuthConfiguration {

    /** Reloj inyectable para que las pruebas controlen vencimientos y bloqueos. */
    @Bean
    Clock authClock() {
        return Clock.systemUTC();
    }

    @Bean
    PasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder(10);
    }
}
