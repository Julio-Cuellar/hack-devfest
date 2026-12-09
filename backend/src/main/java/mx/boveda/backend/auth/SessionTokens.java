package mx.boveda.backend.auth;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.util.Base64;
import java.util.HexFormat;

/** Genera tokens de sesión opacos y calcula el hash que se guarda en la base de datos. */
public final class SessionTokens {

    /** Prefijo que distingue un token de sesión de los tokens demo. */
    public static final String PREFIX = "bvs_";

    private static final SecureRandom RANDOM = new SecureRandom();

    private SessionTokens() {
    }

    /** "bvs_" + 32 bytes aleatorios en base64url sin relleno (47 caracteres en total). */
    public static String newToken() {
        byte[] bytes = new byte[32];
        RANDOM.nextBytes(bytes);
        return PREFIX + Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
    }

    /** SHA-256 en hexadecimal minúscula (64 caracteres). */
    public static String hash(String token) {
        try {
            byte[] digest = MessageDigest.getInstance("SHA-256").digest(token.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(digest);
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
