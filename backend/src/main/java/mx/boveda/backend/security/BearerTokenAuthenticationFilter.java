package mx.boveda.backend.security;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Clock;
import java.util.List;
import java.util.UUID;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import mx.boveda.backend.auth.AuthSession;
import mx.boveda.backend.auth.AppUser;
import mx.boveda.backend.auth.AuthSessionRepository;
import mx.boveda.backend.auth.SessionTokens;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.filter.OncePerRequestFilter;

/** Authenticates requests using the configured synthetic bearer tokens. */
public class BearerTokenAuthenticationFilter extends OncePerRequestFilter {
    private final String ownerToken;
    private final String accountantToken;
    private final AuthSessionRepository sessions;
    private final Clock clock;
    private final JwtService jwt;
    @PersistenceContext private EntityManager entityManager;

    public BearerTokenAuthenticationFilter(String ownerToken, String accountantToken,
                                           AuthSessionRepository sessions, Clock clock, JwtService jwt) {
        this.ownerToken = ownerToken;
        this.accountantToken = accountantToken;
        this.sessions = sessions;
        this.clock = clock;
        this.jwt = jwt;
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
            throws ServletException, IOException {
        if (SecurityContextHolder.getContext().getAuthentication() == null) {
            String header = request.getHeader("Authorization");
            if (header != null && header.startsWith("Bearer ")) {
                String candidate = header.substring(7);
                Role role = matches(candidate, ownerToken) ? Role.OWNER
                        : matches(candidate, accountantToken) ? Role.ACCOUNTANT : null;
                if (role != null) {
                    var auth = new UsernamePasswordAuthenticationToken(role.value(), null,
                            List.of(new SimpleGrantedAuthority(role.authority())));
                    auth.setDetails(TenantContext.demo(role));
                    SecurityContextHolder.getContext().setAuthentication(auth);
                } else if (candidate.chars().filter(c -> c == '.').count() == 2) {
                    authenticateJwt(candidate);
                } else if (candidate.startsWith(SessionTokens.PREFIX)) {
                    sessions.findByTokenHash(SessionTokens.hash(candidate))
                            .filter(session -> session.isActive(clock.instant()))
                            .filter(session -> session.getUser().isActive())
                            .ifPresent(session -> {
                                AppUser user = session.getUser();
                                var auth = new UsernamePasswordAuthenticationToken(user.getRole().value(), null,
                                        List.of(new SimpleGrantedAuthority(user.getRole().authority())));
                                auth.setDetails(new SessionDetails(user, session.getId()));
                                SecurityContextHolder.getContext().setAuthentication(auth);
                            });
                }
            }
        }
        chain.doFilter(request, response);
    }

    private void authenticateJwt(String token) {
        try {
            JwtService.Claims claims = jwt.verify(token);
            AuthSession session = entityManager.createQuery(
                            "select s from AuthSession s join fetch s.user where s.id = :id", AuthSession.class)
                    .setParameter("id", claims.sessionId()).getResultList().stream().findFirst().orElse(null);
            if (session == null || !session.isActive(clock.instant())) return;
            AppUser user = session.getUser();
            if (!user.isActive() || !user.getId().equals(claims.subject())) return;
            var auth = new UsernamePasswordAuthenticationToken(user.getRole().value(), null,
                    List.of(new SimpleGrantedAuthority(user.getRole().authority())));
            auth.setDetails(new SessionDetails(user, session.getId()));
            SecurityContextHolder.getContext().setAuthentication(auth);
        } catch (JwtService.InvalidTokenException | IllegalArgumentException invalid) {
            // Invalid bearer credentials are rejected by the configured authentication entry point.
        }
    }

    static boolean matches(String candidate, String configured) {
        if (candidate == null || candidate.isBlank() || configured == null || configured.isBlank()) return false;
        return MessageDigest.isEqual(candidate.getBytes(StandardCharsets.UTF_8), configured.getBytes(StandardCharsets.UTF_8));
    }

    /** Session metadata for API handlers; the principal remains the role string used by existing controllers. */
    public record SessionDetails(AppUser user, java.util.UUID sessionId) {
    }
}
