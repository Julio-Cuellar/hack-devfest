package mx.boveda.backend.security;

import java.util.Set;
import java.util.UUID;
import mx.boveda.backend.auth.AppUser;
import mx.boveda.backend.tenancy.Organization;
import mx.boveda.backend.tenancy.Permission;

/**
 * Quién llama y de qué empresa. Es la ÚNICA fuente de la organización para filtrar datos: nunca sale del cuerpo
 * ni de la URL de la petición. {@code userId} es null con los tokens demo.
 */
public record TenantContext(UUID organizationId, UUID userId, Role role, Set<Permission> permissions) {

    public static TenantContext demo(Role role) {
        return new TenantContext(Organization.DEMO_ID, null, role, Permission.all());
    }

    /** Un usuario sin organización (anterior a la multiempresa) pertenece a la organización demo. */
    public static TenantContext of(AppUser user) {
        UUID org = user.getOrganizationId() != null ? user.getOrganizationId() : Organization.DEMO_ID;
        return new TenantContext(org, user.getId(), user.getRole(), user.effectivePermissions());
    }

    public boolean isOwner() {
        return role == Role.OWNER;
    }

    public boolean has(Permission permission) {
        return permissions.contains(permission);
    }
}
