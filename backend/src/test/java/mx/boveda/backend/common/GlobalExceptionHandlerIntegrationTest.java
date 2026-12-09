package mx.boveda.backend.common;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import mx.boveda.backend.support.IntegrationTest;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.*;

@IntegrationTest
@Import(GlobalExceptionHandlerIntegrationTest.Routes.class)
@TestPropertySource(properties = "boveda.security.owner-token=errors-owner-synthetic")
class GlobalExceptionHandlerIntegrationTest {
    @Autowired MockMvc mvc;

    @Test void validationErrorsReturn422Fields() throws Exception {
        mvc.perform(post("/api/test/valid").header("Authorization", "Bearer errors-owner-synthetic")
                        .contentType(MediaType.APPLICATION_JSON).content("{\"name\":\"\"}"))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.error.code").value("validation_failed"))
                .andExpect(jsonPath("$.error.fields[0].field").value("name"));
    }

    @Test void malformedJsonReturns422() throws Exception {
        mvc.perform(post("/api/test/valid").header("Authorization", "Bearer errors-owner-synthetic")
                        .contentType(MediaType.APPLICATION_JSON).content("{"))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.error.code").value("validation_failed"))
                .andExpect(jsonPath("$.error.message").value("El cuerpo de la petición no es válido."));
    }

    @Test void missingRouteReturns404() throws Exception {
        mvc.perform(get("/api/does-not-exist").header("Authorization", "Bearer errors-owner-synthetic"))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.error.code").value("not_found"));
    }

    @Test void unexpectedExceptionIsSanitized() throws Exception {
        mvc.perform(get("/api/test/boom").header("Authorization", "Bearer errors-owner-synthetic"))
                .andExpect(status().isInternalServerError()).andExpect(jsonPath("$.error.code").value("internal_error"))
                .andExpect(jsonPath("$.error.message").value("Ocurrió un error interno."))
                .andExpect(jsonPath("$.error.message").value(org.hamcrest.Matchers.not(org.hamcrest.Matchers.containsString("synthetic-private-detail"))));
    }

    @TestConfiguration(proxyBeanMethods = false)
    static class Routes { @Bean TestController testController() { return new TestController(); } }

    @RestController
    static class TestController {
        @PostMapping("/api/test/valid") String valid(@Valid @RequestBody Payload payload) { return payload.name(); }
        @GetMapping("/api/test/boom") String boom() { throw new IllegalStateException("synthetic-private-detail"); }
    }
    record Payload(@NotBlank String name) {}
}
