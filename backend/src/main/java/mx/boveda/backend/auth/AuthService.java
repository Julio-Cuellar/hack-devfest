package mx.boveda.backend.auth;

import jakarta.persistence.EntityManager;
import java.time.Clock;
import java.time.Duration;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;
import mx.boveda.backend.common.ApiException;
import mx.boveda.backend.common.FieldError;
import mx.boveda.backend.security.JwtService;
import mx.boveda.backend.security.Role;
import mx.boveda.backend.team.TeamInvitation;
import mx.boveda.backend.team.TeamInvitationRepository;
import mx.boveda.backend.tenancy.Organization;
import mx.boveda.backend.tenancy.OrganizationRepository;
import mx.boveda.backend.tenancy.Permission;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

@Service
public class AuthService {
    private static final String INVALID_CREDENTIALS = "Correo o contraseña incorrectos.";
    private static final String DUPLICATE_EMAIL = "Ya existe una cuenta con ese correo.";
    private static final String INVALID_INVITE = "El código de invitación no es válido.";
    private final AppUserRepository users;
    private final AuthSessionRepository sessions;
    private final TeamInvitationRepository invitations;
    private final OrganizationRepository organizations;
    private final EntityManager entityManager;
    private final AuthRequestValidator validator;
    private final LoginAttemptLimiter limiter;
    private final PasswordEncoder passwords;
    private final Clock clock;
    private final Duration sessionTtl;
    private final String dummyPasswordHash;
    private final TransactionTemplate transactions;
    private final JwtService jwt;

    public AuthService(AppUserRepository users, AuthSessionRepository sessions, TeamInvitationRepository invitations,
            OrganizationRepository organizations, EntityManager entityManager, AuthRequestValidator validator,
            LoginAttemptLimiter limiter, PasswordEncoder passwords, Clock authClock,
            PlatformTransactionManager transactionManager,
            @Value("${boveda.auth.session-ttl:12h}") Duration sessionTtl, JwtService jwt) {
        this.users = users;
        this.sessions = sessions;
        this.invitations = invitations;
        this.organizations = organizations;
        this.entityManager = entityManager;
        this.validator = validator;
        this.limiter = limiter;
        this.passwords = passwords;
        this.clock = authClock;
        this.sessionTtl = sessionTtl;
        this.dummyPasswordHash = passwords.encode(UUID.randomUUID().toString());
        this.transactions = new TransactionTemplate(transactionManager);
        this.jwt = jwt;
    }

    public AuthResponses.SessionResponse register(RegisterRequest request) {
        List<FieldError> errors = validator.registrationErrors(request);
        if (request != null && (request.inviteCode() == null || request.inviteCode().isBlank())
                && "accountant".equalsIgnoreCase(request.role() == null ? "" : request.role().trim())) {
            errors.add(new FieldError("inviteCode", "Para registrarte como contador necesitas un código de invitación."));
        }
        if (!errors.isEmpty()) throw ApiException.validation("Hay datos inválidos.", errors);
        String email = validator.normalizeEmail(request.email());
        String hash = passwords.encode(request.password());
        try {
            return transactions.execute(status -> {
                java.time.Instant now = clock.instant();
                TeamInvitation invitation = null;
                UUID organizationId;
                Role role;
                Set<Permission> permissions = null;
                if (request.inviteCode() != null && !request.inviteCode().isBlank()) {
                    byte[] candidateHash = SessionTokens.hash(request.inviteCode()).getBytes(java.nio.charset.StandardCharsets.US_ASCII);
                    List<TeamInvitation> candidates = entityManager.createQuery("select i from TeamInvitation i", TeamInvitation.class)
                            .setLockMode(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE).getResultList();
                    for (TeamInvitation candidate : candidates) {
                        boolean matches = java.security.MessageDigest.isEqual(candidateHash,
                                candidate.getCodeHash().getBytes(java.nio.charset.StandardCharsets.US_ASCII));
                        if (matches) invitation = candidate;
                    }
                    if (invitation == null || !invitation.isUsable(now) || !invitation.getEmail().equals(email)) {
                        throw ApiException.validation("Hay datos inválidos.", List.of(new FieldError("inviteCode", INVALID_INVITE)));
                    }
                    if (users.existsByEmail(email)) throw duplicateEmail();
                    organizationId = invitation.getOrganizationId();
                    permissions = invitation.getPermissions();
                    role = Role.ACCOUNTANT;
                } else {
                    role = request.role() == null || request.role().isBlank() ? Role.OWNER
                            : Role.valueOf(request.role().trim().toUpperCase(Locale.ROOT));
                    if (role != Role.OWNER) throw ApiException.validation("Hay datos inválidos.",
                            List.of(new FieldError("inviteCode", "Para registrarte como contador necesitas un código de invitación.")));
                    if (users.existsByEmail(email)) throw duplicateEmail();
                    Organization organization = organizations.saveAndFlush(new Organization(validator.normalizeDisplayName(request.displayName())));
                    organizationId = organization.getId();
                }
                AppUser user = users.saveAndFlush(new AppUser(email, validator.normalizeDisplayName(request.displayName()),
                        hash, role, organizationId, permissions));
                String placeholder = SessionTokens.newToken();
                AuthSession session = sessions.saveAndFlush(new AuthSession(user, SessionTokens.hash(placeholder), now, now.plus(sessionTtl)));
                String token = jwt.issue(user.getId(), organizationId, user.getRole(),
                        Permission.values(user.effectivePermissions()), session.getId());
                entityManager.createQuery("update AuthSession s set s.tokenHash = :hash where s.id = :id")
                        .setParameter("hash", SessionTokens.hash(token)).setParameter("id", session.getId()).executeUpdate();
                if (invitation != null) invitation.accept(user.getId(), now);
                return response(token, session.getExpiresAt(), user, organizationId);
            });
        } catch (DataIntegrityViolationException duplicateRace) {
            throw duplicateEmail();
        }
    }

    @Transactional
    public AuthResponses.SessionResponse login(LoginRequest request) {
        List<FieldError> errors = validator.loginErrors(request);
        if (!errors.isEmpty()) throw ApiException.validation("Hay datos inválidos.", errors);
        String email = validator.normalizeEmail(request.email());
        limiter.check(email);
        AppUser user = users.findByEmail(email).orElse(null);
        String hash = user == null ? dummyPasswordHash : user.getPasswordHash();
        boolean matches = passwords.matches(request.password(), hash);
        if (user == null || !matches || !user.isActive()) {
            limiter.failed(email);
            throw ApiException.unauthorized(INVALID_CREDENTIALS);
        }
        limiter.succeeded(email);
        UUID organizationId = user.getOrganizationId() == null ? Organization.DEMO_ID : user.getOrganizationId();
        String placeholder = SessionTokens.newToken();
        java.time.Instant now = clock.instant();
        AuthSession session = sessions.saveAndFlush(new AuthSession(user, SessionTokens.hash(placeholder), now, now.plus(sessionTtl)));
        String token = jwt.issue(user.getId(), organizationId, user.getRole(), Permission.values(user.effectivePermissions()), session.getId());
        entityManager.createQuery("update AuthSession s set s.tokenHash = :hash where s.id = :id")
                .setParameter("hash", SessionTokens.hash(token)).setParameter("id", session.getId()).executeUpdate();
        return response(token, session.getExpiresAt(), user, organizationId);
    }

    private AuthResponses.SessionResponse response(String token, java.time.Instant expiresAt, AppUser user, UUID orgId) {
        String name = organizations.findById(orgId).map(Organization::getName).orElse(Organization.DEMO_NAME);
        return new AuthResponses.SessionResponse(token, expiresAt, AuthResponses.UserResponse.from(user),
                new AuthResponses.OrganizationResponse(orgId.toString(), name), Permission.values(user.effectivePermissions()));
    }
    private ApiException duplicateEmail() {
        return ApiException.validation("Hay datos inválidos.", List.of(new FieldError("email", DUPLICATE_EMAIL)));
    }
}
