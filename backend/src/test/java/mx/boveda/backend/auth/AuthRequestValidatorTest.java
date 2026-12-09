package mx.boveda.backend.auth;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import org.junit.jupiter.api.Test;

class AuthRequestValidatorTest {
    private final AuthRequestValidator validator = new AuthRequestValidator();

    @Test void normalizesEmailAndDisplayNameBeforeValidation() {
        RegisterRequest request = new RegisterRequest("  ANA@Empresa.MX ", "Clave-segura-2026", " Ana Pérez ", "accountant", null);
        assertThat(validator.normalizeEmail(request.email())).isEqualTo("ana@empresa.mx");
        assertThat(validator.normalizeDisplayName(request.displayName())).isEqualTo("Ana Pérez");
        assertThat(validator.registrationErrors(request)).isEmpty();
    }

    @Test void reportsAllRegistrationValidationFailuresWithContractMessages() {
        RegisterRequest request = new RegisterRequest(" no es correo ", "corta", " ", "admin", "");
        List<mx.boveda.backend.common.FieldError> errors = validator.registrationErrors(request);
        assertThat(errors).containsExactlyInAnyOrder(
                new mx.boveda.backend.common.FieldError("email", "Escribe un correo válido."),
                new mx.boveda.backend.common.FieldError("password", "La contraseña debe tener al menos 10 caracteres."),
                new mx.boveda.backend.common.FieldError("password", "La contraseña debe incluir letras y números."),
                new mx.boveda.backend.common.FieldError("displayName", "El nombre debe tener entre 2 y 80 caracteres."),
                new mx.boveda.backend.common.FieldError("role", "Elige un rol válido."));
    }

    @Test void validatesEveryPasswordRuleIncludingUtf8ByteLimitAndEmailEquality() {
        assertThat(validator.registrationErrors(new RegisterRequest("ana@empresa.mx", "ana@empresa.mx", "Ana", "accountant", null)))
                .contains(new mx.boveda.backend.common.FieldError("password", "La contraseña no puede ser tu correo."));
        String tooManyBytes = "á".repeat(37) + "1a";
        assertThat(tooManyBytes.getBytes(java.nio.charset.StandardCharsets.UTF_8)).hasSizeGreaterThan(72);
        assertThat(validator.registrationErrors(new RegisterRequest("ana@empresa.mx", tooManyBytes, "Ana", "accountant", null)))
                .contains(new mx.boveda.backend.common.FieldError("password", "La contraseña no puede pasar de 72 bytes."));
    }

    @Test void usesExactMessagesForLengthComplexityAndEmailEqualityRules() {
        assertThat(validator.registrationErrors(new RegisterRequest("ana@empresa.mx", "abc", "Ana", "accountant", null)))
                .contains(new mx.boveda.backend.common.FieldError("password", "La contraseña debe tener al menos 10 caracteres."),
                        new mx.boveda.backend.common.FieldError("password", "La contraseña debe incluir letras y números."));
        assertThat(validator.registrationErrors(new RegisterRequest("ana@empresa.mx", "á".repeat(37) + "1a", "Ana", "accountant", null)))
                .contains(new mx.boveda.backend.common.FieldError("password", "La contraseña no puede pasar de 72 bytes."));
        assertThat(validator.registrationErrors(new RegisterRequest("ana@empresa.mx", "ANA@EMPRESA.MX", "Ana", "accountant", null)))
                .contains(new mx.boveda.backend.common.FieldError("password", "La contraseña no puede ser tu correo."));
        assertThat(validator.registrationErrors(new RegisterRequest("x".repeat(250) + "@a.mx", "Clave-segura-2026", "Ana", "accountant", null)))
                .contains(new mx.boveda.backend.common.FieldError("email", "Escribe un correo válido."));
        assertThat(validator.registrationErrors(new RegisterRequest("ana@empresa.mx", "Clave-segura-2026", "N".repeat(81), "accountant", null)))
                .contains(new mx.boveda.backend.common.FieldError("displayName", "El nombre debe tener entre 2 y 80 caracteres."));
    }

    @Test void requiresInvitationOnlyForOwnerAndRequiresLoginFields() {
        assertThat(validator.registrationErrors(new RegisterRequest("ana@empresa.mx", "Clave-segura-2026", "Ana", "owner", " ")))
                .contains(new mx.boveda.backend.common.FieldError("inviteCode", "El código de invitación es obligatorio para el rol de dueño."));
        assertThat(validator.loginErrors(new LoginRequest(" ", " ")))
                .contains(new mx.boveda.backend.common.FieldError("email", "Escribe un correo válido."),
                        new mx.boveda.backend.common.FieldError("password", "La contraseña es obligatoria."));
    }
}
