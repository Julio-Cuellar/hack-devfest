package mx.boveda.backend.security;

import java.util.Map;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api")
public class MeController {
    @GetMapping("/me")
    public Map<String, Object> me(Authentication authentication) {
        boolean owner = authentication.getAuthorities().stream()
                .anyMatch(authority -> Role.OWNER.authority().equals(authority.getAuthority()));
        return Map.of("role", owner ? Role.OWNER.value() : Role.ACCOUNTANT.value(),
                "permissions", Map.of("createOrder", !owner, "rejectOrder", owner, "requestReview", owner));
    }
}
