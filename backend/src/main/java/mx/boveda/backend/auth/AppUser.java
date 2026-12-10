package mx.boveda.backend.auth;

import jakarta.persistence.Column;
import jakarta.persistence.Convert;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;
import mx.boveda.backend.security.Role;
import mx.boveda.backend.tenancy.Permission;
import mx.boveda.backend.tenancy.PermissionSetConverter;

/** Usuario real de la plataforma. El correo se guarda en minúsculas y es único; nunca se guarda la contraseña, solo su hash BCrypt. */
@Entity
@Table(name = "app_users")
public class AppUser {

    @Id
    private UUID id;

    @Column(nullable = false, unique = true, length = 254)
    private String email;

    @Column(name = "display_name", nullable = false, length = 80)
    private String displayName;

    @Column(name = "password_hash", nullable = false, length = 100)
    private String passwordHash;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 16)
    private Role role;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    /** Empresa a la que pertenece. NULL solo en usuarios anteriores a la multiempresa (equivalen a la organización demo). */
    @Column(name = "organization_id")
    private UUID organizationId;

    /** Permisos por función. NULL = sin dato (usuario anterior): se trata como todos. El dueño siempre tiene todos. */
    @Convert(converter = PermissionSetConverter.class)
    @Column(name = "permissions", length = 400)
    private Set<Permission> permissions;

    /** Cuando el dueño revoca a un contador: no puede iniciar sesión ni usar sesiones abiertas. */
    @Column(name = "disabled_at")
    private Instant disabledAt;

    protected AppUser() {
    }

    public AppUser(String email, String displayName, String passwordHash, Role role) {
        this(email, displayName, passwordHash, role, null, null);
    }

    public AppUser(String email, String displayName, String passwordHash, Role role,
                   UUID organizationId, Set<Permission> permissions) {
        this.organizationId = organizationId;
        this.permissions = permissions;
        this.id = UUID.randomUUID();
        this.email = email.toLowerCase(Locale.ROOT);
        this.displayName = displayName;
        this.passwordHash = passwordHash;
        this.role = role;
        this.createdAt = Instant.now();
    }

    public UUID getId() { return id; }
    public String getEmail() { return email; }
    public String getDisplayName() { return displayName; }
    public String getPasswordHash() { return passwordHash; }
    public Role getRole() { return role; }
    public Instant getCreatedAt() { return createdAt; }
    public UUID getOrganizationId() { return organizationId; }
    public Instant getDisabledAt() { return disabledAt; }

    public boolean isActive() { return disabledAt == null; }

    /** Permisos vigentes: el dueño siempre todos; un usuario anterior sin dato, todos; si no, los concedidos. */
    public Set<Permission> effectivePermissions() {
        if (role == Role.OWNER || permissions == null) {
            return Permission.all();
        }
        Set<Permission> copy = java.util.EnumSet.noneOf(Permission.class);
        copy.addAll(permissions);
        return copy;
    }

    public void changePermissions(Set<Permission> newPermissions) { this.permissions = newPermissions; }

    public void disable(Instant now) { this.disabledAt = now; }

    public void assignOrganization(UUID id) { this.organizationId = id; }
}
