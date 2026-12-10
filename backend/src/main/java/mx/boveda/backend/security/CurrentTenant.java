package mx.boveda.backend.security;

import mx.boveda.backend.common.ApiException;
import mx.boveda.backend.tenancy.Permission;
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

    /** Exige un permiso por función. El dueño siempre lo tiene. Sin él: 403 con mensaje fijo. */
    public static TenantContext require(Permission permission) {
        TenantContext tenant = get();
        if (!tenant.has(permission)) {
            throw ApiException.forbidden("No tienes permiso para esta acción.");
        }
        return tenant;
    }
}
