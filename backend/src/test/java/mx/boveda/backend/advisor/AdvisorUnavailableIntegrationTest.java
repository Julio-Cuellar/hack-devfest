package mx.boveda.backend.advisor;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import mx.boveda.backend.support.IntegrationTest;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;

@IntegrationTest
@TestPropertySource(properties = {
        "boveda.security.owner-token=advisor-unavailable-synthetic",
        "boveda.advisor.mode=unavailable"
})
class AdvisorUnavailableIntegrationTest {
    @Autowired MockMvc mvc;

    @Test void reportsUnavailableAndReturns503ForAdvice() throws Exception {
        mvc.perform(get("/api/advisor/status").header("Authorization", "Bearer advisor-unavailable-synthetic"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("not_connected"))
                .andExpect(jsonPath("$.llm").value(false));
        mvc.perform(post("/api/advisor/messages").header("Authorization", "Bearer advisor-unavailable-synthetic")
                        .contentType(MediaType.APPLICATION_JSON).content("{\"messages\":[{\"text\":\"consulta\"}]}"))
                .andExpect(status().isServiceUnavailable())
                .andExpect(jsonPath("$.error.code").value("advisor_not_connected"));
    }
}
