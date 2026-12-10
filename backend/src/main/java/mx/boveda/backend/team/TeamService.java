package mx.boveda.backend.team;

import jakarta.persistence.EntityManager;
import java.security.SecureRandom;
import java.time.Clock;
import java.time.Duration;
import java.util.Base64;
import java.util.EnumSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;
import mx.boveda.backend.auth.AppUser;
import mx.boveda.backend.auth.AppUserRepository;
import mx.boveda.backend.auth.AuthSessionRepository;
import mx.boveda.backend.auth.SessionTokens;
import mx.boveda.backend.common.ApiException;
import mx.boveda.backend.common.FieldError;
import mx.boveda.backend.security.CurrentTenant;
import mx.boveda.backend.security.Role;
import mx.boveda.backend.tenancy.Permission;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class TeamService {
    private static final SecureRandom RANDOM = new SecureRandom();
    private final TeamInvitationRepository invitations;
    private final AppUserRepository users;
    private final AuthSessionRepository sessions;
    private final EntityManager entityManager;
    private final Clock clock;

    public TeamService(TeamInvitationRepository invitations, AppUserRepository users, AuthSessionRepository sessions,
                       EntityManager entityManager, Clock authClock) {
        this.invitations = invitations;
        this.users = users;
        this.sessions = sessions;
        this.entityManager = entityManager;
        this.clock = authClock;
    }

    @Transactional
    public InvitationCreated invite(String email, List<String> permissionValues) {
        if (email == null || email.isBlank() || permissionValues == null) throw invalid("permissions", "Datos inválidos.");
        Set<Permission> permissions = parsePermissions(permissionValues);
        String normalized = email.trim().toLowerCase(Locale.ROOT);
        if (!normalized.matches("^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$")) throw invalid("email", "Escribe un correo válido.");
        String code = "bvi_" + Base64.getUrlEncoder().withoutPadding().encodeToString(randomBytes(32));
        var tenant = CurrentTenant.get();
        var now = clock.instant();
        TeamInvitation invitation = invitations.save(new TeamInvitation(tenant.organizationId(), normalized,
                SessionTokens.hash(code), permissions, tenant.userId(), now, now.plus(Duration.ofDays(7))));
        return new InvitationCreated(invitation.getId(), normalized, Permission.values(permissions), code, invitation.getExpiresAt());
    }

    @Transactional(readOnly = true)
    public TeamView team() {
        var tenant = CurrentTenant.get();
        List<MemberView> members = users.findAll().stream()
                .filter(user -> tenant.organizationId().equals(user.getOrganizationId()))
                .map(user -> new MemberView(user.getId(), user.getEmail(), user.getDisplayName(), user.getRole().value(),
                        Permission.values(user.effectivePermissions()), user.getCreatedAt(), user.isActive())).toList();
        List<InvitationView> inviteViews = invitations.findByOrganization(tenant.organizationId()).stream()
                .map(invitation -> new InvitationView(invitation.getId(), invitation.getEmail(),
                        Permission.values(invitation.getPermissions()), invitation.getExpiresAt(), status(invitation))).toList();
        return new TeamView(members, inviteViews);
    }

    @Transactional
    public MemberView updatePermissions(UUID id, List<String> permissionValues) {
        AppUser member = member(id);
        if (member.getRole() == Role.OWNER) throw ApiException.invalidState("El dueño no se puede editar.", null);
        Set<Permission> parsed = parsePermissions(permissionValues);
        member.changePermissions(parsed);
        return view(member);
    }

    @Transactional
    public void removeMember(UUID id) {
        AppUser member = member(id);
        if (member.getRole() == Role.OWNER) throw ApiException.invalidState("No se puede quitar al dueño.", null);
        member.disable(clock.instant());
        entityManager.createQuery("update AuthSession s set s.revokedAt = :now where s.user.id = :id and s.revokedAt is null")
                .setParameter("now", clock.instant()).setParameter("id", member.getId()).executeUpdate();
    }

    @Transactional
    public void revokeInvitation(UUID id) {
        TeamInvitation invitation = invitations.findById(id).filter(i -> i.getOrganizationId().equals(CurrentTenant.get().organizationId()))
                .orElseThrow(() -> ApiException.notFound("No se encontró el recurso."));
        if (!invitation.isUsable(clock.instant())) throw ApiException.invalidState("La invitación ya no está pendiente.", null);
        invitation.revoke(clock.instant());
    }

    private AppUser member(UUID id) {
        return users.findById(id).filter(user -> CurrentTenant.get().organizationId().equals(user.getOrganizationId()))
                .orElseThrow(() -> ApiException.notFound("No se encontró el recurso."));
    }
    private MemberView view(AppUser user) {
        return new MemberView(user.getId(), user.getEmail(), user.getDisplayName(), user.getRole().value(),
                Permission.values(user.effectivePermissions()), user.getCreatedAt(), user.isActive());
    }
    private String status(TeamInvitation invitation) {
        if (invitation.getAcceptedAt() != null) return "accepted";
        if (invitation.getRevokedAt() != null) return "revoked";
        if (!clock.instant().isBefore(invitation.getExpiresAt())) return "expired";
        return "pending";
    }
    private Set<Permission> parsePermissions(List<String> values) {
        try {
            EnumSet<Permission> result = EnumSet.noneOf(Permission.class);
            for (String value : values) result.add(Permission.fromValue(value));
            return result;
        } catch (RuntimeException invalid) {
            throw invalid("permissions", "Hay permisos desconocidos.");
        }
    }
    private ApiException invalid(String field, String message) {
        return ApiException.validation("Hay datos inválidos.", List.of(new FieldError(field, message)));
    }
    private byte[] randomBytes(int size) { byte[] bytes = new byte[size]; RANDOM.nextBytes(bytes); return bytes; }

    public record InvitationCreated(UUID id, String email, List<String> permissions, String code, java.time.Instant expiresAt) { }
    public record TeamView(List<MemberView> members, List<InvitationView> invitations) { }
    public record MemberView(UUID id, String email, String displayName, String role, List<String> permissions,
                             java.time.Instant createdAt, boolean active) { }
    public record InvitationView(UUID id, String email, List<String> permissions, java.time.Instant expiresAt, String status) { }
}
