package mx.boveda.backend.auth;

import java.time.Instant;
import mx.boveda.backend.security.Role;
import java.util.List;

/** DTOs públicos de autenticación. Nunca incluyen el hash de la contraseña. */
public final class AuthResponses {

    private AuthResponses() {
    }

    public record UserResponse(String id, String email, String displayName, Role role, Instant createdAt) {
        public static UserResponse from(AppUser user) {
            return new UserResponse(user.getId().toString(), user.getEmail(), user.getDisplayName(),
                    user.getRole(), user.getCreatedAt());
        }
    }

    /** Respuesta de registro y de inicio de sesión. El token solo se entrega aquí. */
    public record OrganizationResponse(String id, String name) { }
    public record SessionResponse(String token, Instant expiresAt, UserResponse user,
                                  OrganizationResponse organization, List<String> grants) {
    }
}
