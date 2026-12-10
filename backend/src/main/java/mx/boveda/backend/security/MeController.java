package mx.boveda.backend.security;

import java.util.Map;
import java.util.LinkedHashMap;
import mx.boveda.backend.auth.AuthResponses;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import mx.boveda.backend.tenancy.Organization;
import mx.boveda.backend.tenancy.OrganizationRepository;

@RestController
@RequestMapping("/api")
public class MeController {
    private final OrganizationRepository organizations;
    public MeController(OrganizationRepository organizations) { this.organizations = organizations; }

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
        var organization = organizations.findById(tenant.organizationId()).orElse(null);
        result.put("organization", Map.of("id", tenant.organizationId().toString(),
                "name", organization == null ? Organization.DEMO_NAME : organization.getName()));
        result.put("grants", mx.boveda.backend.tenancy.Permission.values(tenant.permissions()));
        return result;
    }
}
