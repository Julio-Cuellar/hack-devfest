package mx.boveda.backend.auth;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.core.JsonProcessingException;
import java.util.List;
import mx.boveda.backend.common.ApiException;
import mx.boveda.backend.common.FieldError;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/auth")
public class AuthController {
    private final AuthService auth;
    private final ObjectMapper mapper;

    public AuthController(AuthService auth, ObjectMapper mapper) {
        this.auth = auth;
        this.mapper = mapper;
    }

    @PostMapping(value = "/register", consumes = MediaType.APPLICATION_JSON_VALUE)
    public ResponseEntity<AuthResponses.SessionResponse> register(@RequestBody(required = false) String body) {
        RegisterRequest request = parseRegister(body);
        return ResponseEntity.status(HttpStatus.CREATED).body(auth.register(request));
    }

    @PostMapping(value = "/login", consumes = MediaType.APPLICATION_JSON_VALUE)
    public AuthResponses.SessionResponse login(@RequestBody(required = false) String body) {
        return auth.login(parseLogin(body));
    }

    private RegisterRequest parseRegister(String body) {
        JsonNode node = parse(body);
        return new RegisterRequest(text(node, "email"), text(node, "password"), text(node, "displayName"),
                text(node, "role"), text(node, "inviteCode"));
    }

    private LoginRequest parseLogin(String body) {
        JsonNode node = parse(body);
        return new LoginRequest(text(node, "email"), text(node, "password"));
    }

    private JsonNode parse(String body) {
        if (body == null || body.isBlank()) return null;
        try {
            JsonNode node = mapper.readTree(body);
            return node != null && node.isObject() ? node : null;
        } catch (JsonProcessingException invalidJson) {
            return null;
        }
    }

    private String text(JsonNode node, String name) {
        JsonNode value = node == null ? null : node.get(name);
        return value == null || value.isNull() || !value.isValueNode() ? null : value.asText();
    }
}
