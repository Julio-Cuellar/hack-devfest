package mx.boveda.backend.security;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import mx.boveda.backend.support.IntegrationTest;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;

@IntegrationTest
@TestPropertySource(properties = {"boveda.security.owner-token=", "boveda.security.accountant-token="})
class EmptyTokenIntegrationTest {
    @Autowired MockMvc mvc;

    @Test void emptyConfiguredTokensAndEmptyBearerNeverAuthenticate() throws Exception {
        mvc.perform(get("/api/me").header("Authorization", "Bearer "))
                .andExpect(status().isUnauthorized()).andExpect(jsonPath("$.error.code").value("unauthorized"));
        mvc.perform(get("/api/me").header("Authorization", "Bearer"))
                .andExpect(status().isUnauthorized()).andExpect(jsonPath("$.error.code").value("unauthorized"));
    }
}
