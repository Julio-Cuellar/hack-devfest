package mx.boveda.backend.support;

import java.time.Instant;
import java.util.Set;
import java.util.UUID;
import mx.boveda.backend.auth.AppUser;
import mx.boveda.backend.auth.AppUserRepository;
import mx.boveda.backend.auth.AuthSession;
import mx.boveda.backend.auth.AuthSessionRepository;
import mx.boveda.backend.auth.SessionTokens;
import mx.boveda.backend.security.Role;
import mx.boveda.backend.tenancy.Permission;

/**
 * Crea un usuario de una organización con una sesión abierta y devuelve su token Bearer.
 * Sirve para probar el aislamiento entre empresas sin depender del registro ni del JWT.
 * El llamador limpia {@code auth_sessions} y {@code app_users} en sus @BeforeEach/@AfterEach.
 */
public final class TenantFixtures {

    private TenantFixtures() {
    }

    public static String bearer(AppUserRepository users, AuthSessionRepository sessions, UUID organizationId,
                                Role role, Set<Permission> permissions, String email) {
        AppUser user = users.save(new AppUser(email, "Usuario de prueba", "hash-de-prueba", role,
                organizationId, permissions));
        String token = SessionTokens.newToken();
        Instant now = Instant.now();
        sessions.save(new AuthSession(user, SessionTokens.hash(token), now, now.plusSeconds(3600)));
        return "Bearer " + token;
    }
}
