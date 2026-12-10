package mx.boveda.backend.security;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.DeserializationFeature;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.List;
import java.util.UUID;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import mx.boveda.backend.tenancy.Permission;

/** Minimal HS256 JWT codec; algorithm, issuer and audience are fixed by the service. */
public final class JwtService {
    private static final String ISSUER = "boveda";
    private static final String AUDIENCE = "boveda-app";
    private static final String ALGORITHM = "HmacSHA256";
    private static final Base64.Encoder ENCODER = Base64.getUrlEncoder().withoutPadding();
    private static final Base64.Decoder DECODER = Base64.getUrlDecoder();

    private final byte[] secret;
    private final Clock clock;
    private final Duration ttl;
    private final ObjectMapper mapper;

    public JwtService(String secret, Clock clock, Duration ttl, ObjectMapper mapper) {
        this(secret == null ? null : secret.getBytes(StandardCharsets.UTF_8), clock, ttl, mapper);
    }

    public JwtService(byte[] secret, Clock clock, Duration ttl) {
        this(secret, clock, ttl, new ObjectMapper());
    }

    public JwtService(byte[] secret, Clock clock, Duration ttl, ObjectMapper mapper) {
        if (secret == null || secret.length < 32) {
            throw new IllegalArgumentException("AUTH_JWT_SECRET debe tener al menos 32 bytes.");
        }
        if (ttl == null || ttl.isZero() || ttl.isNegative()) throw new IllegalArgumentException("JWT TTL must be positive.");
        this.secret = secret.clone();
        this.clock = clock;
        this.ttl = ttl;
        this.mapper = mapper;
    }

    public String issue(UUID subject, UUID organizationId, Role role, List<String> grants, UUID sessionId) {
        Instant now = clock.instant();
        var header = java.util.Map.of("alg", "HS256", "typ", "JWT");
        var claims = new java.util.LinkedHashMap<String, Object>();
        claims.put("iss", ISSUER);
        claims.put("aud", AUDIENCE);
        claims.put("sub", subject.toString());
        claims.put("org", organizationId.toString());
        claims.put("role", role.value());
        claims.put("grants", grants);
        claims.put("jti", sessionId.toString());
        claims.put("iat", now.getEpochSecond());
        claims.put("exp", now.plus(ttl).getEpochSecond());
        try {
            String unsigned = encode(mapper.writeValueAsBytes(header)) + "." + encode(mapper.writeValueAsBytes(claims));
            return unsigned + "." + encode(sign(unsigned));
        } catch (JsonProcessingException | GeneralSecurityException e) {
            throw new IllegalStateException("No se pudo emitir la sesión.", e);
        }
    }

    public Claims verify(String token) {
        if (token == null) throw invalid();
        String[] parts = token.split("\\.", -1);
        if (parts.length != 3 || parts[0].isEmpty() || parts[1].isEmpty() || parts[2].isEmpty()) throw invalid();
        try {
            JsonNode header = mapper.reader().with(DeserializationFeature.FAIL_ON_READING_DUP_TREE_KEY)
                    .readTree(DECODER.decode(parts[0]));
            if (header == null || !header.isObject() || header.size() != 2
                    || !"HS256".equals(text(header, "alg")) || !"JWT".equals(text(header, "typ"))) throw invalid();
            byte[] actual = DECODER.decode(parts[2]);
            if (!MessageDigest.isEqual(sign(parts[0] + "." + parts[1]), actual)) throw invalid();
            JsonNode body = mapper.reader().with(DeserializationFeature.FAIL_ON_READING_DUP_TREE_KEY)
                    .readTree(DECODER.decode(parts[1]));
            if (body == null || !body.isObject() || !ISSUER.equals(text(body, "iss"))
                    || !AUDIENCE.equals(text(body, "aud"))) throw invalid();
            UUID subject = UUID.fromString(requiredText(body, "sub"));
            UUID org = UUID.fromString(requiredText(body, "org"));
            UUID jti = UUID.fromString(requiredText(body, "jti"));
            Role role = Role.valueOf(requiredText(body, "role").toUpperCase(java.util.Locale.ROOT));
            JsonNode grantsNode = body.get("grants");
            if (grantsNode == null || !grantsNode.isArray()) throw invalid();
            List<String> grants = new java.util.ArrayList<>();
            for (JsonNode grant : grantsNode) {
                if (!grant.isTextual()) throw invalid();
                Permission.fromValue(grant.asText());
                grants.add(grant.asText());
            }
            Instant issuedAt = Instant.ofEpochSecond(requiredLong(body, "iat"));
            Instant expiresAt = Instant.ofEpochSecond(requiredLong(body, "exp"));
            if (!expiresAt.isAfter(clock.instant()) || expiresAt.isBefore(issuedAt)) throw invalid();
            return new Claims(subject, org, role, List.copyOf(grants), jti, issuedAt, expiresAt);
        } catch (IllegalArgumentException | java.io.IOException | GeneralSecurityException | java.time.DateTimeException e) {
            throw invalid();
        }
    }

    private String text(JsonNode node, String name) {
        JsonNode value = node.get(name);
        return value != null && value.isTextual() ? value.asText() : null;
    }
    private String requiredText(JsonNode node, String name) {
        String value = text(node, name);
        if (value == null || value.isBlank()) throw invalid();
        return value;
    }
    private long requiredLong(JsonNode node, String name) {
        JsonNode value = node.get(name);
        if (value == null || !value.canConvertToLong()) throw invalid();
        return value.longValue();
    }
    private String encode(byte[] bytes) { return ENCODER.encodeToString(bytes); }
    private byte[] sign(String value) throws GeneralSecurityException {
        Mac mac = Mac.getInstance(ALGORITHM);
        mac.init(new SecretKeySpec(secret, ALGORITHM));
        return mac.doFinal(value.getBytes(StandardCharsets.US_ASCII));
    }
    private InvalidTokenException invalid() { return new InvalidTokenException(); }

    public record Claims(UUID subject, UUID organizationId, Role role, List<String> grants,
                         UUID sessionId, Instant issuedAt, Instant expiresAt) { }
    public static final class InvalidTokenException extends RuntimeException {
        public InvalidTokenException() { super("JWT inválido."); }
    }
}
