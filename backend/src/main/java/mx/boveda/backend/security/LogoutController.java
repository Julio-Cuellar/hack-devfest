package mx.boveda.backend.security;

import java.time.Clock;
import mx.boveda.backend.auth.AuthSessionRepository;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.transaction.annotation.Transactional;

@RestController
public class LogoutController {
    private final AuthSessionRepository sessions;
    private final Clock clock;

    public LogoutController(AuthSessionRepository sessions, Clock clock) {
        this.sessions = sessions;
        this.clock = clock;
    }

    @PostMapping("/api/auth/logout")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Transactional
    public void logout(Authentication authentication) {
        Object details = authentication.getDetails();
        if (details instanceof BearerTokenAuthenticationFilter.SessionDetails session) {
            sessions.revoke(session.sessionId(), clock.instant());
        }
    }
}
