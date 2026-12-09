package mx.boveda.backend.common;

import java.util.List;
import org.springframework.http.HttpStatus;

/**
 * Error de negocio con el formato único de SPEC-001: { "error": { "code", "message", "fields?" }, "order?" }.
 * Quien lanza solo elige la fábrica; el GlobalExceptionHandler (paquete common, agente de plataforma)
 * lo convierte en JSON. "order" es el DTO de orden actual cuando el error es de estado (409/503).
 */
public class ApiException extends RuntimeException {

    private final HttpStatus status;
    private final String code;
    private final List<FieldError> fields;
    private final transient Object order;

    private ApiException(HttpStatus status, String code, String message, List<FieldError> fields, Object order) {
        super(message);
        this.status = status;
        this.code = code;
        this.fields = fields;
        this.order = order;
    }

    public static ApiException unauthorized(String message) {
        return new ApiException(HttpStatus.UNAUTHORIZED, "unauthorized", message, null, null);
    }

    public static ApiException forbidden(String message) {
        return new ApiException(HttpStatus.FORBIDDEN, "forbidden", message, null, null);
    }

    public static ApiException notFound(String message) {
        return new ApiException(HttpStatus.NOT_FOUND, "not_found", message, null, null);
    }

    /** order es el DTO de orden actual para que la pantalla se refresque. */
    public static ApiException invalidState(String message, Object order) {
        return new ApiException(HttpStatus.CONFLICT, "invalid_state", message, null, order);
    }

    public static ApiException validation(String message, List<FieldError> fields) {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "validation_failed", message, fields, null);
    }

    public static ApiException tangemNotConnected(Object order) {
        return new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "tangem_not_connected",
                "Tangem pendiente de conexión", null, order);
    }

    public HttpStatus status() { return status; }
    public String code() { return code; }
    public List<FieldError> fields() { return fields; }
    public Object order() { return order; }
}
