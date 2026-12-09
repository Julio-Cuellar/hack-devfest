package mx.boveda.backend.auth;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import org.junit.jupiter.api.Test;

class LoginAttemptLimiterTest {
    @Test void blocksAtConfiguredThresholdAndExpiresAgainstInjectedClock() {
        MutableClock clock = new MutableClock(Instant.parse("2026-12-09T12:00:00Z"));
        LoginAttemptLimiter limiter = new LoginAttemptLimiter(clock, 5, Duration.ofMinutes(15));
        for (int i = 0; i < 5; i++) limiter.failed("ana@empresa.mx");
        assertThatThrownBy(() -> limiter.check("ana@empresa.mx"))
                .isInstanceOf(TooManyAttemptsException.class)
                .extracting("retryAfterSeconds").isEqualTo(900L);
        clock.advance(Duration.ofMinutes(15));
        limiter.check("ana@empresa.mx");
        limiter.succeeded("ana@empresa.mx");
        assertThat(limiter.failedAttempts("ana@empresa.mx")).isZero();
    }

    @Test void normalizesKeysCountsUnknownEmailsAndSuccessResetsOnlyThatEmail() {
        LoginAttemptLimiter limiter = new LoginAttemptLimiter(Clock.systemUTC(), 2, Duration.ofMinutes(1));
        limiter.failed("  NO-EXISTE@EMPRESA.MX ");
        assertThat(limiter.failedAttempts("no-existe@empresa.mx")).isEqualTo(1);
        limiter.failed("otra@empresa.mx");
        limiter.succeeded("no-existe@empresa.mx");
        assertThat(limiter.failedAttempts("no-existe@empresa.mx")).isZero();
        assertThat(limiter.failedAttempts("otra@empresa.mx")).isEqualTo(1);
    }

    private static final class MutableClock extends Clock {
        private Instant instant;
        private MutableClock(Instant instant) { this.instant = instant; }
        void advance(Duration duration) { instant = instant.plus(duration); }
        @Override public ZoneOffset getZone() { return ZoneOffset.UTC; }
        @Override public Clock withZone(java.time.ZoneId zone) { return this; }
        @Override public Instant instant() { return instant; }
    }
}
