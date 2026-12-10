package mx.boveda.backend.advisor;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.List;
import mx.boveda.backend.common.ApiException;
import mx.boveda.backend.common.FieldError;

public class N8nAdvisorGateway implements AdvisorGateway {
    private final URI baseUri;
    private final String secret;
    private final Duration timeout;
    private final HttpClient client;
    private final ObjectMapper mapper = new ObjectMapper();

    public N8nAdvisorGateway(String url, String secret, Duration timeout) {
        this.baseUri = URI.create(url.endsWith("/") ? url.substring(0, url.length() - 1) : url);
        this.secret = secret;
        this.timeout = timeout;
        this.client = HttpClient.newBuilder().version(HttpClient.Version.HTTP_1_1).connectTimeout(timeout).build();
    }

    @Override public AdvisorStatus status() {
        try {
            var request = HttpRequest.newBuilder(baseUri.resolve("/webhook/boveda-advisor-health"))
                    .timeout(timeout).header("X-Boveda-Secret", secret).GET().build();
            var response = client.send(request, HttpResponse.BodyHandlers.ofString());
            JsonNode json = mapper.readTree(response.body());
            if (response.statusCode() < 200 || response.statusCode() >= 300 || !json.path("ok").asBoolean()) {
                return pending();
            }
            boolean llm = json.path("llm").asBoolean(false);
            return new AdvisorStatus("connected", llm,
                    llm ? "Asesor conectado" : "Asesor sin modelo de IA: solo formulario guiado");
        } catch (Exception ignored) {
            return pending();
        }
    }

    @Override public AdvisorReply advise(AdvisorRequest request) {
        try {
            String body = mapper.writeValueAsString(request);
            var httpRequest = HttpRequest.newBuilder(baseUri.resolve("/webhook/boveda-advisor"))
                    .timeout(timeout).header("Content-Type", "application/json")
                    .header("X-Boveda-Secret", secret)
                    .POST(HttpRequest.BodyPublishers.ofString(body)).build();
            var response = client.send(httpRequest, HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() == 400) throw validationError(response.body());
            if (response.statusCode() < 200 || response.statusCode() >= 300) {
                throw new AdvisorNotConnectedException();
            }
            JsonNode json = mapper.readTree(response.body());
            if (!json.path("action").isTextual() || !json.path("text").isTextual()
                    || !json.path("kind").isTextual()) {
                throw new AdvisorNotConnectedException();
            }
            String semaphore = json.path("semaphore").isNull() || json.path("semaphore").isMissingNode()
                    ? null : json.path("semaphore").asText();
            List<String> warnings = mapper.convertValue(json.path("warnings"),
                    mapper.getTypeFactory().constructCollectionType(List.class, String.class));
            return new AdvisorReply(json.path("action").asText(), json.path("text").asText(), semaphore,
                    json.path("kind").asText(), warnings == null ? List.of() : warnings);
        } catch (ApiException e) {
            throw e;
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new AdvisorNotConnectedException();
        } catch (IOException | RuntimeException e) {
            throw new AdvisorNotConnectedException();
        }
    }

    private RuntimeException validationError(String body) {
        try {
            JsonNode error = mapper.readTree(body).path("error");
            if (!"validation_failed".equals(error.path("code").asText())) {
                return new AdvisorNotConnectedException();
            }
            List<FieldError> fields = mapper.convertValue(error.path("fields"),
                    mapper.getTypeFactory().constructCollectionType(List.class, FieldError.class));
            List<FieldError> safeFields = fields == null ? List.of() : fields.stream()
                    .map(field -> new FieldError(redact(field.field()), redact(field.message()))).toList();
            return ApiException.validation("Revisa los datos del asesor.", safeFields);
        } catch (Exception ignored) {
            return new AdvisorNotConnectedException();
        }
    }

    private String redact(String value) {
        return value == null ? null : value.replace(secret, "[redacted]");
    }

    private static AdvisorStatus pending() {
        return new AdvisorStatus("not_connected", false, UnavailableAdvisorGateway.PENDING);
    }
}
