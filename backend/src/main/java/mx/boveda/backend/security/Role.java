package mx.boveda.backend.security;

import com.fasterxml.jackson.annotation.JsonValue;

/** Roles de SPEC-001. Se usan con @PreAuthorize("hasRole('OWNER')") y @PreAuthorize("hasRole('ACCOUNTANT')"). */
public enum Role {
    OWNER("owner"),
    ACCOUNTANT("accountant");

    private final String value;

    Role(String value) {
        this.value = value;
    }

    @JsonValue
    public String value() {
        return value;
    }

    /** Autoridad de Spring Security. */
    public String authority() {
        return "ROLE_" + name();
    }
}
