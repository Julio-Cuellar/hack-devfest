package mx.boveda.backend.common;

import static org.assertj.core.api.Assertions.assertThat;

import jakarta.validation.ConstraintViolationException;
import java.util.Set;
import org.junit.jupiter.api.Test;

class GlobalExceptionHandlerUnitTest {
    private final GlobalExceptionHandler handler = new GlobalExceptionHandler();

    @Test void businessExceptionPreservesStatusFieldsAndOrder() {
        var error = ApiException.invalidState("Estado no válido", "current-order");
        var response = handler.handleApi(error);
        assertThat(response.getStatusCode().value()).isEqualTo(409);
        assertThat(response.getBody()).containsEntry("order", "current-order");
        assertThat(((java.util.Map<?, ?>) response.getBody().get("error")).get("code")).isEqualTo("invalid_state");
    }

    @Test void emptyConstraintViolationsStillUseValidationContract() {
        var response = handler.handleConstraintViolation(new ConstraintViolationException(Set.of()));
        assertThat(response.getStatusCode().value()).isEqualTo(422);
        assertThat(((java.util.Map<?, ?>) response.getBody().get("error")).get("code")).isEqualTo("validation_failed");
    }

    @Test void bodyOmitsOptionalFieldsAndOrderWhenAbsent() {
        var body = GlobalExceptionHandler.body("sample", "message", null, null);
        assertThat(body).containsOnlyKeys("error");
        assertThat((java.util.Map<String, Object>) body.get("error")).containsOnlyKeys("code", "message");
    }
}
