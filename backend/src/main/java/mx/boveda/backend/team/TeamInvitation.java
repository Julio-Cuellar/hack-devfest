package mx.boveda.backend.team;

import jakarta.persistence.Column;
import jakarta.persistence.Convert;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;
import mx.boveda.backend.tenancy.Permission;
import mx.boveda.backend.tenancy.PermissionSetConverter;

/**
 * Invitación de un solo uso para que un contador se una a la organización de un dueño.
 * Solo se guarda el hash SHA-256 del código; el código en claro se entrega una vez al dueño.
 */
@Entity
@Table(name = "team_invitations")
public class TeamInvitation {

    @Id
    private UUID id;

    @Column(name = "organization_id", nullable = false)
    private UUID organizationId;

    /** Correo invitado, en minúsculas. Solo esa persona puede usar el código. */
    @Column(nullable = false, length = 254)
    private String email;

    @Column(name = "code_hash", nullable = false, unique = true, length = 64)
    private String codeHash;

    @Convert(converter = PermissionSetConverter.class)
    @Column(nullable = false, length = 400)
    private Set<Permission> permissions;

    @Column(name = "created_by", nullable = false)
    private UUID createdBy;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "expires_at", nullable = false)
    private Instant expiresAt;

    @Column(name = "accepted_at")
    private Instant acceptedAt;

    @Column(name = "accepted_by")
    private UUID acceptedBy;

    @Column(name = "revoked_at")
    private Instant revokedAt;

    protected TeamInvitation() {
    }

    public TeamInvitation(UUID organizationId, String email, String codeHash, Set<Permission> permissions,
                          UUID createdBy, Instant createdAt, Instant expiresAt) {
        this.id = UUID.randomUUID();
        this.organizationId = organizationId;
        this.email = email.toLowerCase(Locale.ROOT);
        this.codeHash = codeHash;
        this.permissions = permissions;
        this.createdBy = createdBy;
        this.createdAt = createdAt;
        this.expiresAt = expiresAt;
    }

    /** Vigente: ni usada, ni revocada, ni vencida. */
    public boolean isUsable(Instant now) {
        return acceptedAt == null && revokedAt == null && now.isBefore(expiresAt);
    }

    public void accept(UUID userId, Instant now) {
        this.acceptedAt = now;
        this.acceptedBy = userId;
    }

    public void revoke(Instant now) {
        this.revokedAt = now;
    }

    public UUID getId() { return id; }
    public UUID getOrganizationId() { return organizationId; }
    public String getEmail() { return email; }
    public String getCodeHash() { return codeHash; }
    public Set<Permission> getPermissions() { return permissions; }
    public UUID getCreatedBy() { return createdBy; }
    public Instant getCreatedAt() { return createdAt; }
    public Instant getExpiresAt() { return expiresAt; }
    public Instant getAcceptedAt() { return acceptedAt; }
    public UUID getAcceptedBy() { return acceptedBy; }
    public Instant getRevokedAt() { return revokedAt; }
}
