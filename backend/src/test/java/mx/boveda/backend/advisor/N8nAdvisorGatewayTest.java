package mx.boveda.backend.advisor;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.sun.net.httpserver.HttpServer;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.List;
import java.util.concurrent.atomic.AtomicReference;
import mx.boveda.backend.common.ApiException;
import mx.boveda.backend.common.FieldError;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

class N8nAdvisorGatewayTest {
    private static final String SECRET = "test-secret-that-must-not-leak";
    private HttpServer server;
    private N8nAdvisorGateway gateway;

    @BeforeEach void createServer() throws Exception {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        gateway = new N8nAdvisorGateway("http://127.0.0.1:" + server.getAddress().getPort(), SECRET,
                Duration.ofMillis(120));
    }

    @AfterEach void stopServer() { if (server != null) server.stop(0); }

    @Test void postsRequestWithSecretAndMapsReply() throws Exception {
        AtomicReference<String> receivedSecret = new AtomicReference<>();
        AtomicReference<String> receivedBody = new AtomicReference<>();
        server.createContext("/webhook/boveda-advisor", exchange -> {
            receivedSecret.set(exchange.getRequestHeaders().getFirst("X-Boveda-Secret"));
            receivedBody.set(new String(exchange.getRequestBody().readAllBytes(), StandardCharsets.UTF_8));
            respond(exchange, 200, "{\"action\":\"answer\",\"text\":\"Respuesta\",\"semaphore\":\"yellow\",\"kind\":\"tienda\",\"warnings\":[\"cetes_respaldo:1\"]}");
        });
        server.start();

        assertThat(gateway.advise(new AdvisorRequest(List.of(new AdvisorMessage("consulta")), null, null)))
                .isEqualTo(new AdvisorReply("answer", "Respuesta", "yellow", "tienda", List.of("cetes_respaldo:1")));
        assertThat(receivedSecret.get()).isEqualTo(SECRET);
        assertThat(receivedBody.get()).contains("\"messages\"").contains("consulta");
    }

    @Test void mapsBadRequestFieldsToValidationError() throws Exception {
        respond("/webhook/boveda-advisor", 400,
                "{\"error\":{\"code\":\"validation_failed\",\"message\":\"Datos inválidos\",\"fields\":[{\"field\":\"messages\",\"message\":\"Texto requerido\"}]}}");
        server.start();

        assertThatThrownBy(() -> gateway.advise(new AdvisorRequest(List.of(), null, null)))
                .isInstanceOfSatisfying(ApiException.class, e -> {
                    assertThat(e.status().value()).isEqualTo(422);
                    assertThat(e.code()).isEqualTo("validation_failed");
                    assertThat(e.fields()).containsExactly(new FieldError("messages", "Texto requerido"));
                    assertThat(e.getMessage()).doesNotContain(SECRET);
                });
    }

    @Test void mapsServerErrorAndInvalidJsonToNotConnected() throws Exception {
        respond("/webhook/boveda-advisor", 500, "{}");
        server.start();
        assertUnavailable();
        server.stop(0);
        server = newServerAtSamePort();
        respond("/webhook/boveda-advisor", 200, "not-json");
        server.start();
        assertUnavailable();
    }

    @Test void mapsTimeoutToNotConnected() throws Exception {
        server.createContext("/webhook/boveda-advisor", exchange -> {
            try {
                Thread.sleep(300);
                respond(exchange, 200, "{}");
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
            } finally { exchange.close(); }
        });
        server.start();
        assertUnavailable();
    }

    @Test void statusReportsConnectedWithAndWithoutLlm() throws Exception {
        AtomicReference<String> receivedSecret = new AtomicReference<>();
        server.createContext("/webhook/boveda-advisor-health", exchange -> {
            receivedSecret.set(exchange.getRequestHeaders().getFirst("X-Boveda-Secret"));
            respond(exchange, 200, "{\"ok\":true,\"llm\":true}");
        });
        server.start();
        assertThat(gateway.status()).isEqualTo(new AdvisorStatus("connected", true, "Asesor conectado"));
        assertThat(receivedSecret.get()).isEqualTo(SECRET);
        server.stop(0);
        server = newServerAtSamePort();
        respond("/webhook/boveda-advisor-health", 200, "{\"ok\":true,\"llm\":false}");
        server.start();
        assertThat(gateway.status()).isEqualTo(new AdvisorStatus("connected", false,
                "Asesor sin modelo de IA: solo formulario guiado"));
    }

    @Test void healthFailureOrFalseOkReportsPending() throws Exception {
        respond("/webhook/boveda-advisor-health", 200, "{\"ok\":false,\"llm\":true}");
        server.start();
        assertPending();
        server.stop(0);
        server = newServerAtSamePort();
        respond("/webhook/boveda-advisor-health", 500, "{}");
        server.start();
        assertPending();
    }

    private void assertUnavailable() {
        assertThatThrownBy(() -> gateway.advise(new AdvisorRequest(List.of(new AdvisorMessage("safe")), null, null)))
                .isInstanceOf(AdvisorNotConnectedException.class)
                .hasMessage("Asesor pendiente de conexión");
    }

    private void assertPending() {
        assertThat(gateway.status()).isEqualTo(new AdvisorStatus("not_connected", false,
                "Asesor pendiente de conexión"));
    }

    private HttpServer newServerAtSamePort() throws Exception {
        int port = server.getAddress().getPort();
        return HttpServer.create(new InetSocketAddress("127.0.0.1", port), 0);
    }

    private void respond(String path, int status, String body) {
        server.createContext(path, exchange -> respond(exchange, status, body));
    }

    private static void respond(com.sun.net.httpserver.HttpExchange exchange, int status, String body)
            throws java.io.IOException {
        byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
        exchange.getResponseHeaders().add("Content-Type", "application/json");
        exchange.sendResponseHeaders(status, bytes.length);
        exchange.getResponseBody().write(bytes);
        exchange.close();
    }
}
