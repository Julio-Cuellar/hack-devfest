package mx.boveda.backend.security;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

class BearerTokenAuthenticationFilterTest {
    @Test void comparisonAcceptsExactNonblankTokenAndRejectsInvalidOrBlankValues() {
        assertThat(BearerTokenAuthenticationFilter.matches("synthetic-secret", "synthetic-secret")).isTrue();
        assertThat(BearerTokenAuthenticationFilter.matches("synthetic-secret", "synthetic-secreu")).isFalse();
        assertThat(BearerTokenAuthenticationFilter.matches("", "synthetic-secret")).isFalse();
        assertThat(BearerTokenAuthenticationFilter.matches(" ", "synthetic-secret")).isFalse();
        assertThat(BearerTokenAuthenticationFilter.matches("synthetic-secret", " ")).isFalse();
        assertThat(BearerTokenAuthenticationFilter.matches("synthetic-secret", "")).isFalse();
    }
}
