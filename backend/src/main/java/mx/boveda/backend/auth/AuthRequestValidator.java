package mx.boveda.backend.auth;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.regex.Pattern;
import mx.boveda.backend.common.FieldError;
import mx.boveda.backend.security.Role;
import org.springframework.stereotype.Component;

@Component
public class AuthRequestValidator {
    private static final Pattern EMAIL = Pattern.compile("^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?(?:\\.[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?)+$");

    public String normalizeEmail(String email) {
        return email == null ? "" : email.trim().toLowerCase(Locale.ROOT);
    }

    public String normalizeDisplayName(String displayName) {
        return displayName == null ? "" : displayName.trim();
    }

    public List<FieldError> registrationErrors(RegisterRequest request) {
        List<FieldError> errors = new ArrayList<>();
        String email = normalizeEmail(request == null ? null : request.email());
        String password = request == null ? null : request.password();
        String name = normalizeDisplayName(request == null ? null : request.displayName());
        String role = request == null || request.role() == null ? "" : request.role().trim();
        if (email.isEmpty() || email.length() > 254 || !EMAIL.matcher(email).matches()) {
            errors.add(new FieldError("email", "Escribe un correo válido."));
        }
        validatePassword(password, email, errors);
        int nameCharacters = name.codePointCount(0, name.length());
        if (nameCharacters < 2 || nameCharacters > 80) {
            errors.add(new FieldError("displayName", "El nombre debe tener entre 2 y 80 caracteres."));
        }
        if (!Role.OWNER.value().equals(role) && !Role.ACCOUNTANT.value().equals(role)) {
            errors.add(new FieldError("role", "Elige un rol válido."));
        }
        if (Role.OWNER.value().equals(role) && (request.inviteCode() == null || request.inviteCode().trim().isEmpty())) {
            errors.add(new FieldError("inviteCode", "El código de invitación es obligatorio para el rol de dueño."));
        }
        return errors;
    }

    public List<FieldError> loginErrors(LoginRequest request) {
        List<FieldError> errors = new ArrayList<>();
        String email = normalizeEmail(request == null ? null : request.email());
        String password = request == null ? null : request.password();
        if (email.isEmpty() || email.length() > 254 || !EMAIL.matcher(email).matches()) {
            errors.add(new FieldError("email", "Escribe un correo válido."));
        }
        if (password == null || password.isBlank()) {
            errors.add(new FieldError("password", "La contraseña es obligatoria."));
        }
        return errors;
    }

    private void validatePassword(String password, String email, List<FieldError> errors) {
        if (password == null || password.isEmpty()) {
            errors.add(new FieldError("password", "La contraseña es obligatoria."));
            return;
        }
        if (password.codePointCount(0, password.length()) < 10) {
            errors.add(new FieldError("password", "La contraseña debe tener al menos 10 caracteres."));
        }
        if (password.getBytes(StandardCharsets.UTF_8).length > 72) {
            errors.add(new FieldError("password", "La contraseña no puede pasar de 72 bytes."));
        }
        if (password.codePoints().noneMatch(Character::isLetter) || password.codePoints().noneMatch(Character::isDigit)) {
            errors.add(new FieldError("password", "La contraseña debe incluir letras y números."));
        }
        if (!email.isEmpty() && password.equalsIgnoreCase(email)) {
            errors.add(new FieldError("password", "La contraseña no puede ser tu correo."));
        }
    }
}
