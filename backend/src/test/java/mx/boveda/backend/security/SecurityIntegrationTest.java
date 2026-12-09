package mx.boveda.backend.security;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.options;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.user;

import mx.boveda.backend.support.IntegrationTest;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.test.context.TestPropertySource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.junit.jupiter.api.extension.ExtendWith;

@IntegrationTest
@Import(SecurityIntegrationTest.TestRoutes.class)
@TestPropertySource(properties = {
        "boveda.security.owner-token=synthetic-owner-token",
        "boveda.security.accountant-token=synthetic-accountant-token",
        "boveda.cors.origin=https://frontend.example"
})
@ExtendWith(OutputCaptureExtension.class)
class SecurityIntegrationTest {
    @Autowired MockMvc mvc;

    @Test void missingAndInvalidTokensReturnJson401AndNeverLogTheToken(CapturedOutput output) throws Exception {
        mvc.perform(get("/api/me")).andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.error.code").value("unauthorized"))
                .andExpect(jsonPath("$.error.message").value("Falta el token o no es válido."));
        mvc.perform(get("/api/me").header("Authorization", "Bearer wrong-token"))
                .andExpect(status().isUnauthorized()).andExpect(jsonPath("$.error.code").value("unauthorized"));
        org.assertj.core.api.Assertions.assertThat(output.getAll()).doesNotContain("wrong-token");
    }

    @Test void ownerAndAccountantSeeExactPermissions() throws Exception {
        mvc.perform(get("/api/me").header("Authorization", "Bearer synthetic-owner-token"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.role").value("owner"))
                .andExpect(jsonPath("$.permissions.createOrder").value(false))
                .andExpect(jsonPath("$.permissions.rejectOrder").value(true))
                .andExpect(jsonPath("$.permissions.requestReview").value(true));
        mvc.perform(get("/api/me").header("Authorization", "Bearer synthetic-accountant-token"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.role").value("accountant"))
                .andExpect(jsonPath("$.permissions.createOrder").value(true))
                .andExpect(jsonPath("$.permissions.rejectOrder").value(false))
                .andExpect(jsonPath("$.permissions.requestReview").value(false));
    }

    @Test void insufficientRoleReturnsJson403() throws Exception {
        mvc.perform(get("/api/test/owner").header("Authorization", "Bearer synthetic-accountant-token"))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.error.code").value("forbidden"))
                .andExpect(jsonPath("$.error.message").value("Tu rol no puede ejecutar esta acción."));
    }

    @Test void preexistingAuthenticationIsNotCleared() throws Exception {
        mvc.perform(get("/api/test/authenticated").with(user("ROLE_ACCOUNTANT")))
                .andExpect(status().isOk());
    }

    @Test void corsAllowsConfiguredOriginAndPreflightMethodsAndHeaders() throws Exception {
        mvc.perform(options("/api/me").header("Origin", "https://frontend.example")
                        .header("Access-Control-Request-Method", "GET")
                        .header("Access-Control-Request-Headers", "authorization,content-type"))
                .andExpect(status().isOk()).andExpect(header().string("Access-Control-Allow-Origin", "https://frontend.example"))
                .andExpect(header().string("Access-Control-Allow-Methods", org.hamcrest.Matchers.containsString("GET")))
                .andExpect(header().string("Access-Control-Allow-Headers", org.hamcrest.Matchers.containsString("authorization")))
                .andExpect(header().doesNotExist("Access-Control-Allow-Credentials"));
        mvc.perform(options("/api/me").header("Origin", "https://evil.example")
                        .header("Access-Control-Request-Method", "GET"))
                .andExpect(header().doesNotExist("Access-Control-Allow-Origin"));
    }

    @TestConfiguration(proxyBeanMethods = false)
    static class TestRoutes {
        @Bean TestController testController() { return new TestController(); }
    }
    @RestController
    static class TestController {
        @GetMapping("/api/test/owner") @PreAuthorize("hasRole('OWNER')")
        String owner() { return "ok"; }
        @GetMapping("/api/test/authenticated") String authenticated() { return "ok"; }
    }
}
