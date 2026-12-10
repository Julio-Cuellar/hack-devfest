package mx.boveda.backend.security;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Base64;
import java.util.List;
import java.util.UUID;
import mx.boveda.backend.tenancy.Permission;
import org.junit.jupiter.api.Test;

class JwtServiceTest {
    private static final byte[] KEY = "synthetic-jwt-secret-with-at-least-32-bytes".getBytes(StandardCharsets.UTF_8);
    private static final Instant NOW = Instant.parse("2026-12-09T12:00:00Z");
    private final Clock clock = Clock.fixed(NOW, ZoneOffset.UTC);
    private final JwtService jwt = new JwtService(KEY, clock, Duration.ofHours(12));
    private final UUID user = UUID.fromString("aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa");
    private final UUID organization = UUID.fromString("bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb");
    private final UUID session = UUID.fromString("cccccccc-cccc-4ccc-8ccc-cccccccccccc");

    @Test void roundTripsExpectedClaimsAndExpiration() {
        String token = jwt.issue(user, organization, Role.ACCOUNTANT,
                List.of(Permission.ORDERS_READ.value()), session);

        JwtService.Claims claims = jwt.verify(token);

        assertThat(claims.subject()).isEqualTo(user);
        assertThat(claims.organizationId()).isEqualTo(organization);
        assertThat(claims.role()).isEqualTo(Role.ACCOUNTANT);
        assertThat(claims.grants()).containsExactly(Permission.ORDERS_READ.value());
        assertThat(claims.sessionId()).isEqualTo(session);
        assertThat(claims.issuedAt()).isEqualTo(NOW);
        assertThat(claims.expiresAt()).isEqualTo(NOW.plus(Duration.ofHours(12)));
    }

    @Test void rejectsTamperedSignature() {
        String token = jwt.issue(user, organization, Role.OWNER, Permission.values(Permission.all()), session);
        String[] parts = token.split("\\.");
        parts[2] = (parts[2].startsWith("A") ? "B" : "A") + parts[2].substring(1);
        String altered = String.join(".", parts);
        assertThatThrownBy(() -> jwt.verify(altered)).isInstanceOf(JwtService.InvalidTokenException.class);
    }

    @Test void rejectsNoneAndUnknownAlgorithmsEvenWhenSignedWithValidKey() throws Exception {
        assertRejectedHeader("{\"alg\":\"none\",\"typ\":\"JWT\"}");
        assertRejectedHeader("{\"alg\":\"HS384\",\"typ\":\"JWT\"}");
        assertRejectedHeader("{\"alg\":\"HS256\",\"typ\":\"JWT\",\"kid\":\"unexpected\"}");
    }

    @Test void rejectsWrongIssuerAudienceAndExpiredTokens() throws Exception {
        assertRejectedPayload("{\"iss\":\"other\",\"aud\":\"boveda-app\",\"sub\":\"" + user
                + "\",\"org\":\"" + organization + "\",\"role\":\"owner\",\"grants\":[],\"jti\":\""
                + session + "\",\"iat\":1796817600,\"exp\":1796860800}");
        assertRejectedPayload("{\"iss\":\"boveda\",\"aud\":\"other\",\"sub\":\"" + user
                + "\",\"org\":\"" + organization + "\",\"role\":\"owner\",\"grants\":[],\"jti\":\""
                + session + "\",\"iat\":1796817600,\"exp\":1796860800}");
        assertRejectedPayload("{\"iss\":\"boveda\",\"aud\":\"boveda-app\",\"sub\":\"" + user
                + "\",\"org\":\"" + organization + "\",\"role\":\"owner\",\"grants\":[],\"jti\":\""
                + session + "\",\"iat\":1796817600,\"exp\":1796817599}");
    }

    @Test void rejectsTokenWithAnythingOtherThanThreeParts() {
        assertThatThrownBy(() -> jwt.verify("a.b")).isInstanceOf(JwtService.InvalidTokenException.class);
        assertThatThrownBy(() -> jwt.verify("a.b.c.d")).isInstanceOf(JwtService.InvalidTokenException.class);
        assertThatThrownBy(() -> jwt.verify("a..c")).isInstanceOf(JwtService.InvalidTokenException.class);
    }

    @Test void rejectsSigningKeysShorterThanThirtyTwoBytes() {
        assertThatThrownBy(() -> new JwtService("short".getBytes(StandardCharsets.UTF_8), clock, Duration.ofHours(12)))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("32 bytes");
    }

    private void assertRejectedHeader(String header) throws Exception {
        String payload = "{\"iss\":\"boveda\",\"aud\":\"boveda-app\",\"sub\":\"" + user
                + "\",\"org\":\"" + organization + "\",\"role\":\"owner\",\"grants\":[],\"jti\":\""
                + session + "\",\"iat\":1796817600,\"exp\":1796860800}";
        assertRejected(compact(header, payload));
    }

    private void assertRejectedPayload(String payload) throws Exception {
        String header = "{\"alg\":\"HS256\",\"typ\":\"JWT\"}";
        assertRejected(compact(header, payload));
    }

    private String compact(String header, String payload) throws Exception {
        Base64.Encoder encoder = Base64.getUrlEncoder().withoutPadding();
        String unsigned = encoder.encodeToString(header.getBytes(StandardCharsets.UTF_8)) + "."
                + encoder.encodeToString(payload.getBytes(StandardCharsets.UTF_8));
        javax.crypto.Mac mac = javax.crypto.Mac.getInstance("HmacSHA256");
        mac.init(new javax.crypto.spec.SecretKeySpec(KEY, "HmacSHA256"));
        return unsigned + "." + encoder.encodeToString(mac.doFinal(unsigned.getBytes(StandardCharsets.US_ASCII)));
    }

    private void assertRejected(String token) {
        assertThatThrownBy(() -> jwt.verify(token)).isInstanceOf(JwtService.InvalidTokenException.class);
    }
}
