package mx.boveda.backend.common;

/** Un campo inválido en una respuesta 422 (validation_failed). */
public record FieldError(String field, String message) {
}
