package mx.boveda.backend.orders;

import java.math.BigDecimal;
import java.util.regex.Pattern;

/** Reglas de negocio constantes de las órdenes (SPEC-001). */
public final class OrderRules {

    /** Decimales máximos del importe. USDC usa 6. */
    public static final int MAX_AMOUNT_SCALE = 6;

    /** Dígitos enteros máximos: payment_orders.amount es numeric(38,18). */
    public static final int MAX_AMOUNT_INTEGER_DIGITS = 20;

    /** Longitud máxima de columnas de texto libre (varchar 255). */
    public static final int MAX_TEXT_LENGTH = 255;

    public static final Pattern DECIMAL = Pattern.compile("^\\d+(\\.\\d+)?$");
    public static final Pattern EVM_ADDRESS = Pattern.compile("^0x[0-9a-fA-F]{40}$");

    public static final String BLOCKED_REASON =
            "El destino solicitado no coincide con el destino registrado del proveedor.";
    public static final String TANGEM_PENDING_REASON = "Tangem pendiente de conexión";

    private OrderRules() {
    }

    /** Dos direcciones coinciden sin distinguir mayúsculas. */
    public static boolean sameDestination(String requested, String registered) {
        return requested != null && requested.equalsIgnoreCase(registered);
    }

    /** Texto decimal sin notación científica, sin ceros de relleno por encima de 2 decimales. */
    public static BigDecimal normalizeAmount(BigDecimal amount) {
        BigDecimal stripped = amount.stripTrailingZeros();
        return stripped.scale() < 2 ? stripped.setScale(2) : stripped;
    }

    public static String truncate(String text) {
        if (text == null || text.length() <= MAX_TEXT_LENGTH) {
            return text;
        }
        return text.substring(0, MAX_TEXT_LENGTH);
    }
}
