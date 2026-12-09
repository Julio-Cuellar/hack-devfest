package mx.boveda.backend.auth;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Locale;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.stereotype.Component;

@Component
public class LoginAttemptLimiter {
    private final Clock clock;
    private final int maxAttempts;
    private final Duration lockout;
    private final ConcurrentHashMap<String, Entry> attempts = new ConcurrentHashMap<>();

    public LoginAttemptLimiter(Clock authClock,
            @org.springframework.beans.factory.annotation.Value("${boveda.auth.max-failed-attempts:5}") int maxAttempts,
            @org.springframework.beans.factory.annotation.Value("${boveda.auth.lockout:15m}") Duration lockout) {
        this.clock = authClock;
        this.maxAttempts = Math.max(1, maxAttempts);
        this.lockout = lockout;
    }

    public void check(String email) {
        Instant now = clock.instant();
        cleanup(now);
        Entry entry = attempts.get(key(email));
        if (entry != null && entry.blockedUntil != null && now.isBefore(entry.blockedUntil)) {
            throw new TooManyAttemptsException(Duration.between(now, entry.blockedUntil).toSeconds() +
                    (Duration.between(now, entry.blockedUntil).toMillisPart() > 0 ? 1 : 0));
        }
        if (entry != null && entry.blockedUntil != null) attempts.remove(key(email), entry);
    }

    public void failed(String email) {
        Instant now = clock.instant();
        cleanup(now);
        attempts.compute(key(email), (key, prior) -> {
            int failures = prior == null || prior.blockedUntil != null && !now.isBefore(prior.blockedUntil)
                    ? 1 : prior.failures + 1;
            return new Entry(failures, failures >= maxAttempts ? now.plus(lockout) : null, now);
        });
    }

    public void succeeded(String email) { attempts.remove(key(email)); }

    public int failedAttempts(String email) {
        Entry entry = attempts.get(key(email));
        return entry == null ? 0 : entry.failures;
    }

    private void cleanup(Instant now) {
        Instant cutoff = now.minus(lockout.multipliedBy(2).compareTo(Duration.ofHours(1)) > 0
                ? lockout.multipliedBy(2) : Duration.ofHours(1));
        attempts.entrySet().removeIf(entry -> entry.getValue().lastAttempt.isBefore(cutoff)
                || entry.getValue().blockedUntil != null && !now.isBefore(entry.getValue().blockedUntil));
    }

    private String key(String email) { return email == null ? "" : email.trim().toLowerCase(Locale.ROOT); }
    private record Entry(int failures, Instant blockedUntil, Instant lastAttempt) { }
}
