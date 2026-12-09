package mx.boveda.backend.advisor;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import mx.boveda.backend.support.IntegrationTest;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.springframework.http.MediaType;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

@IntegrationTest
@TestPropertySource(properties = {
        "boveda.security.owner-token=advisor-owner-synthetic",
        "boveda.security.accountant-token=advisor-accountant-synthetic",
        "boveda.advisor.max-image-bytes=8"
})
@ExtendWith(OutputCaptureExtension.class)
class AdvisorControllerTest {
    @Autowired MockMvc mvc;
    @MockitoBean AdvisorGateway gateway;

    @Test void statusAvailableToBothRolesAndRequiresAuthentication() throws Exception {
        when(gateway.status()).thenReturn(new AdvisorStatus("connected", true, "Asesor conectado"));
        mvc.perform(get("/api/advisor/status")).andExpect(status().isUnauthorized());
        for (String token : new String[]{"advisor-owner-synthetic", "advisor-accountant-synthetic"}) {
            mvc.perform(get("/api/advisor/status").header("Authorization", "Bearer " + token))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("connected"))
                    .andExpect(jsonPath("$.llm").value(true));
        }
    }

    @Test void returnsGatewayReplyUnchangedForValidMessages() throws Exception {
        when(gateway.advise(any())).thenReturn(reply());
        mvc.perform(post("/api/advisor/messages").header("Authorization", "Bearer advisor-accountant-synthetic")
                        .contentType(MediaType.APPLICATION_JSON).content("{\"messages\":[{\"text\":\"consulta válida\"}]}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.action").value("answer"))
                .andExpect(jsonPath("$.text").value("Respuesta"))
                .andExpect(jsonPath("$.semaphore").value("yellow"))
                .andExpect(jsonPath("$.kind").value("tienda"))
                .andExpect(jsonPath("$.warnings[0]").value("cetes_respaldo:1"));
        verify(gateway).advise(any());
    }

    @Test void eachSupportedFormKindIsForwarded() throws Exception {
        when(gateway.advise(any())).thenReturn(reply());
        for (String form : new String[]{
                "{\"kind\":\"tienda\",\"cashPrice\":\"7999.00\",\"payment\":\"149.00\",\"periodicity\":\"semanal\",\"numberOfPayments\":104}",
                "{\"kind\":\"prestamo\",\"lenderName\":\"Prestamista\",\"offeredAmount\":\"3000.00\",\"depositedAmount\":\"2100.00\",\"totalToPay\":\"3600.00\",\"termDays\":7,\"asksAdvance\":false,\"asksContacts\":false,\"asksPhotos\":false,\"pressure\":false}",
                "{\"kind\":\"cobranza\"}"}) {
            mvc.perform(post("/api/advisor/messages").header("Authorization", "Bearer advisor-accountant-synthetic")
                            .contentType(MediaType.APPLICATION_JSON).content("{\"form\":" + form + "}"))
                    .andExpect(status().isOk());
        }
    }

    @Test void reportsAllInputValidationErrorsWithContractFieldNames() throws Exception {
        assertValidation("{}", "messages");
        assertValidation("{\"messages\":[{\"text\":\" \"}]}", "messages");
        assertValidation("{\"messages\":[{\"text\":\"x\"}],\"image\":{\"mediaType\":\"image/gif\",\"dataBase64\":\"***\"}}", "image.mediaType");
        assertValidation("{\"messages\":[{\"text\":\"x\"}],\"image\":{\"mediaType\":\"image/png\",\"dataBase64\":\"***\"}}", "image.dataBase64");
        assertValidation("{\"messages\":[{\"text\":\"x\"}],\"image\":{\"mediaType\":\"image/png\",\"dataBase64\":\"" + java.util.Base64.getEncoder().encodeToString(new byte[9]) + "\"}}", "image");
        assertValidation("{\"messages\":[{\"text\":\"x\"}],\"image\":{\"dataBase64\":\"YQ==\"}}", "image.mediaType");
        assertValidation("{\"form\":{\"kind\":\"otro\"}}", "form.kind");
        assertValidation("{\"form\":{}}", "form.kind");
        assertValidation("{\"form\":{\"kind\":\"tienda\",\"cashPrice\":\"abc\",\"payment\":\"0\",\"periodicity\":\"rara\",\"numberOfPayments\":0}}", "form.cashPrice");
        assertValidation("{\"form\":{\"kind\":\"prestamo\",\"lenderName\":\"\",\"offeredAmount\":\"abc\",\"depositedAmount\":\"1\",\"totalToPay\":\"1\",\"termDays\":0,\"asksAdvance\":\"no\"}}", "form.lenderName");
        assertValidation("{\"form\":{\"kind\":\"prestamo\",\"lenderName\":\"Prestamista\",\"offeredAmount\":\"1\",\"depositedAmount\":\"1\",\"totalToPay\":\"1\",\"termDays\":1}}", "form.asksAdvance");
        assertValidation("{\"messages\":[{\"text\":\"x\"},{\"text\":\"y\"},{\"text\":\"z\"},{\"text\":\"a\"},{\"text\":\"b\"},{\"text\":\"c\"},{\"text\":\"d\"},{\"text\":\"e\"},{\"text\":\"f\"},{\"text\":\"g\"},{\"text\":\"h\"}]}", "messages");
        assertValidation("{\"messages\":[{\"text\":\"" + "x".repeat(2001) + "\"}]}", "messages");
    }

    @Test void propagatesGatewayUnavailableError() throws Exception {
        when(gateway.advise(any())).thenThrow(new AdvisorNotConnectedException());
        mvc.perform(post("/api/advisor/messages").header("Authorization", "Bearer advisor-accountant-synthetic")
                        .contentType(MediaType.APPLICATION_JSON).content("{\"messages\":[{\"text\":\"consulta\"}]}"))
                .andExpect(status().isServiceUnavailable())
                .andExpect(jsonPath("$.error.code").value("advisor_not_connected"))
                .andExpect(jsonPath("$.error.message").value("Asesor pendiente de conexión"));
    }

    @Test void doesNotLogRequestOrResponseBodies(CapturedOutput output) throws Exception {
        when(gateway.advise(any())).thenReturn(new AdvisorReply("answer", "synthetic-private-answer", null, "unknown", java.util.List.of()));
        mvc.perform(post("/api/advisor/messages").header("Authorization", "Bearer advisor-accountant-synthetic")
                        .contentType(MediaType.APPLICATION_JSON).content("{\"messages\":[{\"text\":\"synthetic-private-query\"}],\"image\":{\"mediaType\":\"image/png\",\"dataBase64\":\"c2VjcmV0\"}}"))
                .andExpect(status().isOk());
        org.assertj.core.api.Assertions.assertThat(output.getAll()).doesNotContain("synthetic-private-query", "c2VjcmV0", "synthetic-private-answer");
    }

    private void assertValidation(String payload, String field) throws Exception {
        mvc.perform(post("/api/advisor/messages").header("Authorization", "Bearer advisor-accountant-synthetic")
                        .contentType(MediaType.APPLICATION_JSON).content(payload))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.error.code").value("validation_failed"))
                .andExpect(jsonPath("$.error.fields[*].field").value(org.hamcrest.Matchers.hasItem(field)));
    }

    private static AdvisorReply reply() {
        return new AdvisorReply("answer", "Respuesta", "yellow", "tienda", java.util.List.of("cetes_respaldo:1"));
    }
}
