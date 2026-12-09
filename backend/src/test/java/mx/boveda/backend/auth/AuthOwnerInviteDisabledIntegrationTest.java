package mx.boveda.backend.auth;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import mx.boveda.backend.support.IntegrationTest;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

@IntegrationTest
@TestPropertySource(properties = "boveda.auth.owner-invite-code=")
class AuthOwnerInviteDisabledIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired JdbcTemplate jdbc;

    @BeforeEach void cleanBefore() { clean(); }
    @AfterEach void cleanAfter() { clean(); }
    private void clean() {
        jdbc.update("delete from auth_sessions");
        jdbc.update("delete from app_users");
    }

    @Test void disabledOwnerRegistrationAndWrongCodeReturnIdenticalForbiddenResponse() throws Exception {
        String request = "{\"email\":\"owner@empresa.mx\",\"password\":\"Clave-segura-2026\",\"displayName\":\"Dueña\",\"role\":\"owner\",\"inviteCode\":\"%s\"}";
        MvcResult disabled = register(request.formatted("cualquier-codigo"));
        MvcResult invalid = register(request.formatted("codigo-incorrecto"));
        org.assertj.core.api.Assertions.assertThat(disabled.getResponse().getContentAsString())
                .isEqualTo(invalid.getResponse().getContentAsString());
    }

    private MvcResult register(String body) throws Exception {
        return mvc.perform(post("/api/auth/register").contentType(MediaType.APPLICATION_JSON).content(body))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.error.message").value("El código de invitación no es válido."))
                .andReturn();
    }
}
