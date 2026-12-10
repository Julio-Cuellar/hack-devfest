package mx.boveda.backend.security;

import mx.boveda.backend.common.ApiException;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;

/** Acceso al contexto de organización de la petición en curso. Falla cerrado: sin contexto, 401. */
public final class CurrentTenant {

    private CurrentTenant() {
    }

    public static TenantContext get() {
        Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
        if (authentication != null) {
            Object details = authentication.getDetails();
            if (details instanceof TenantContext tenant) {
                return tenant;
            }
            if (details instanceof BearerTokenAuthenticationFilter.SessionDetails session) {
                return TenantContext.of(session.user());
            }
        }
        throw ApiException.unauthorized("Se requiere autenticación.");
    }
}
