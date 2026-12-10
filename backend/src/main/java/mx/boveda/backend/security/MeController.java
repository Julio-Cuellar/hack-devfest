package mx.boveda.backend.security;

import java.util.Map;
import java.util.LinkedHashMap;
import mx.boveda.backend.auth.AuthResponses;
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
        var result = new LinkedHashMap<String, Object>();
        result.put("role", owner ? Role.OWNER.value() : Role.ACCOUNTANT.value());
        result.put("permissions", Map.of("createOrder", !owner, "rejectOrder", owner, "requestReview", owner));
        Object details = authentication.getDetails();
        AuthResponses.UserResponse user = details instanceof BearerTokenAuthenticationFilter.SessionDetails session
                ? AuthResponses.UserResponse.from(session.user()) : null;
        result.put("user", user);
        TenantContext tenant = CurrentTenant.get();
        result.put("organizationId", tenant.organizationId());
        result.put("grants", mx.boveda.backend.tenancy.Permission.values(tenant.permissions()));
        return result;
    }
}
