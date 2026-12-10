package mx.boveda.backend.auth;

public record RegisterRequest(String email, String password, String displayName, String role, String inviteCode) {
    public RegisterRequest(String email, String password, String displayName, String role) {
        this(email, password, displayName, role, null);
    }
}
