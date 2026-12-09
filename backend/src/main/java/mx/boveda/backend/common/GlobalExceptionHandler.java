package mx.boveda.backend.common;

import java.util.LinkedHashMap;
import java.util.Map;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

/**
 * Formato único de error de SPEC-001. Esta versión solo cubre ApiException; el agente de plataforma agrega
 * validación de Bean Validation, JSON ilegible, ruta inexistente y errores inesperados (sin filtrar detalles).
 */
@RestControllerAdvice
public class GlobalExceptionHandler {

    @ExceptionHandler(ApiException.class)
    public ResponseEntity<Map<String, Object>> handleApi(ApiException e) {
        return ResponseEntity.status(e.status()).body(body(e.code(), e.getMessage(), e.fields(), e.order()));
    }

    /** Construye { "error": { code, message, fields? }, "order"? } */
    public static Map<String, Object> body(String code, String message, Object fields, Object order) {
        Map<String, Object> error = new LinkedHashMap<>();
        error.put("code", code);
        error.put("message", message);
        if (fields != null) {
            error.put("fields", fields);
        }
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("error", error);
        if (order != null) {
            body.put("order", order);
        }
        return body;
    }
}
