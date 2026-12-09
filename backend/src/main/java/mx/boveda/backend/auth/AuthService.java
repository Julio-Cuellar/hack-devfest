package mx.boveda.backend.auth;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Clock;
import java.time.Duration;
import java.util.List;
import java.util.UUID;
import mx.boveda.backend.common.ApiException;
import mx.boveda.backend.common.FieldError;
import mx.boveda.backend.security.Role;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

@Service
public class AuthService {
    private static final String INVALID_CREDENTIALS = "Correo o contraseña incorrectos.";
    private static final String INVALID_INVITATION = "El código de invitación no es válido.";
    private static final String DUPLICATE_EMAIL = "Ya existe una cuenta con ese correo.";

    private final AppUserRepository users;
    private final AuthSessionRepository sessions;
    private final AuthRequestValidator validator;
    private final LoginAttemptLimiter limiter;
    private final PasswordEncoder passwords;
    private final Clock clock;
    private final Duration sessionTtl;
    private final String ownerInviteCode;
    private final String dummyPasswordHash;
    private final TransactionTemplate transactions;

    public AuthService(AppUserRepository users, AuthSessionRepository sessions, AuthRequestValidator validator,
            LoginAttemptLimiter limiter, PasswordEncoder passwords, Clock authClock,
            PlatformTransactionManager transactionManager,
            @Value("${boveda.auth.session-ttl:12h}") Duration sessionTtl,
            @Value("${boveda.auth.owner-invite-code:}") String ownerInviteCode) {
        this.users = users;
        this.sessions = sessions;
        this.validator = validator;
        this.limiter = limiter;
        this.passwords = passwords;
        this.clock = authClock;
        this.sessionTtl = sessionTtl;
        this.ownerInviteCode = ownerInviteCode == null ? "" : ownerInviteCode;
        this.dummyPasswordHash = passwords.encode(UUID.randomUUID().toString());
        this.transactions = new TransactionTemplate(transactionManager);
    }

    public AuthResponses.SessionResponse register(RegisterRequest request) {
        List<FieldError> errors = validator.registrationErrors(request);
        if (!errors.isEmpty()) throw ApiException.validation("Hay datos inválidos.", errors);

        String email = validator.normalizeEmail(request.email());
        String inviteCode = request.inviteCode() == null ? "" : request.inviteCode();
        Role role = Role.valueOf(request.role().trim().toUpperCase(java.util.Locale.ROOT));
        if (role == Role.OWNER && !validInvitation(inviteCode)) {
            throw ApiException.forbidden(INVALID_INVITATION);
        }
        if (users.existsByEmail(email)) throw duplicateEmail();

        String hash = passwords.encode(request.password());
        try {
            return transactions.execute(status -> {
                AppUser user = users.saveAndFlush(new AppUser(email, validator.normalizeDisplayName(request.displayName()), hash, role));
                String token = SessionTokens.newToken();
                java.time.Instant now = clock.instant();
                sessions.saveAndFlush(new AuthSession(user, SessionTokens.hash(token), now, now.plus(sessionTtl)));
                return new AuthResponses.SessionResponse(token, now.plus(sessionTtl), AuthResponses.UserResponse.from(user));
            });
        } catch (DataIntegrityViolationException duplicateRace) {
            throw duplicateEmail();
        }
    }

    public AuthResponses.SessionResponse login(LoginRequest request) {
        List<FieldError> errors = validator.loginErrors(request);
        if (!errors.isEmpty()) throw ApiException.validation("Hay datos inválidos.", errors);

        String email = validator.normalizeEmail(request.email());
        limiter.check(email);
        AppUser user = users.findByEmail(email).orElse(null);
        String hash = user == null ? dummyPasswordHash : user.getPasswordHash();
        boolean matches = passwords.matches(request.password(), hash);
        if (user == null || !matches) {
            limiter.failed(email);
            throw ApiException.unauthorized(INVALID_CREDENTIALS);
        }
        limiter.succeeded(email);
        String token = SessionTokens.newToken();
        java.time.Instant now = clock.instant();
        AuthSession session = sessions.save(new AuthSession(user, SessionTokens.hash(token), now, now.plus(sessionTtl)));
        return new AuthResponses.SessionResponse(token, session.getExpiresAt(), AuthResponses.UserResponse.from(user));
    }

    private boolean validInvitation(String candidate) {
        byte[] expected = ownerInviteCode.getBytes(StandardCharsets.UTF_8);
        byte[] supplied = candidate.getBytes(StandardCharsets.UTF_8);
        return !ownerInviteCode.isEmpty() && MessageDigest.isEqual(expected, supplied);
    }

    private ApiException duplicateEmail() {
        return ApiException.validation("Hay datos inválidos.", List.of(new FieldError("email", DUPLICATE_EMAIL)));
    }
}
