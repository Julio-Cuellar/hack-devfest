package mx.boveda.backend.security;

import static org.assertj.core.api.Assertions.assertThat;

import mx.boveda.backend.support.IntegrationTest;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.ApplicationContext;
import org.springframework.security.core.userdetails.UserDetailsService;

/** Spring Boot crea un usuario "user" con contraseña aleatoria (que escribe en el log) si no hay otro UserDetailsService. Aquí la autenticación es solo por token. */
@IntegrationTest
class NoDefaultUserTest {

    @Autowired ApplicationContext context;

    @Test
    void noDefaultInMemoryUserIsCreated() {
        assertThat(context.getBeansOfType(UserDetailsService.class)).isEmpty();
    }
}
