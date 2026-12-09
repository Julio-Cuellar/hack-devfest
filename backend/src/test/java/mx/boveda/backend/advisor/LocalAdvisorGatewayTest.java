package mx.boveda.backend.advisor;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.sun.net.httpserver.HttpServer;
import java.net.InetSocketAddress;
import java.time.Duration;
import java.util.List;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

class LocalAdvisorGatewayTest {
    private HttpServer server;
    private LocalAdvisorGateway gateway;

    @BeforeEach void startServer() throws Exception {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        gateway = new LocalAdvisorGateway("http://127.0.0.1:" + server.getAddress().getPort(), Duration.ofMillis(120));
    }

    @AfterEach void stopServer() { if (server != null) server.stop(0); }

    @Test void healthReportsConnectedWithAndWithoutLlm() throws Exception {
        respond("/health", 200, "{\"ok\":true,\"llm\":true}");
        server.start();
        assertThat(gateway.status()).isEqualTo(new AdvisorStatus("connected", true, "Asesor conectado"));
        server.stop(0);
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", server.getAddress().getPort()), 0);
        respond("/health", 200, "{\"ok\":true,\"llm\":false}");
        server.start();
        assertThat(gateway.status()).isEqualTo(new AdvisorStatus("connected", false,
                "Asesor sin modelo de IA: solo formulario guiado"));
    }

    @Test void failedHealthReturnsNotConnected() {
        assertThat(gateway.status()).isEqualTo(new AdvisorStatus("not_connected", false,
                "Asesor pendiente de conexión"));
        assertUnavailable();
    }

    @Test void postsRequestAndParsesAllReplyFields() throws Exception {
        respond("/advise", 200, "{\"action\":\"answer\",\"text\":\"Respuesta\",\"semaphore\":\"yellow\",\"kind\":\"tienda\",\"warnings\":[\"cetes_respaldo:1\"]}");
        server.start();
        assertThat(gateway.advise(new AdvisorRequest(List.of(new AdvisorMessage("consulta")), null, null)))
                .isEqualTo(new AdvisorReply("answer", "Respuesta", "yellow", "tienda", List.of("cetes_respaldo:1")));
    }

    @Test void mapsBadRequestFieldsToValidationError() throws Exception {
        respond("/advise", 400, "{\"error\":{\"code\":\"validation_failed\",\"message\":\"Datos inválidos\",\"fields\":[{\"field\":\"messages\",\"message\":\"Texto requerido\"}]}}" );
        server.start();
        assertThatThrownBy(() -> gateway.advise(new AdvisorRequest(List.of(), null, null)))
                .isInstanceOfSatisfying(mx.boveda.backend.common.ApiException.class,
                        e -> {
                            assertThat(e.status().value()).isEqualTo(422);
                            assertThat(e.fields()).contains(new mx.boveda.backend.common.FieldError("messages", "Texto requerido"));
                        });
    }

    @Test void malformedBadRequestDoesNotBecomeAValidationResponse() throws Exception {
        respond("/advise", 400, "{\"error\":{\"code\":\"other\",\"message\":\"request body leaked?\"}}");
        server.start();
        assertUnavailable();
    }

    @Test void mapsServerErrorAndBrokenJsonToUnavailable() throws Exception {
        respond("/advise", 500, "{} "); server.start();
        assertUnavailable();
        server.stop(0);
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", server.getAddress().getPort()), 0);
        respond("/advise", 200, "not-json"); server.start();
        assertUnavailable();
    }

    @Test void mapsSlowResponseToUnavailable() throws Exception {
        server.createContext("/advise", exchange -> {
            try { Thread.sleep(300); exchange.sendResponseHeaders(200, -1); } catch (InterruptedException e) { Thread.currentThread().interrupt(); }
            finally { exchange.close(); }
        }); server.start();
        assertUnavailable();
    }

    private void assertUnavailable() {
        assertThatThrownBy(() -> gateway.advise(new AdvisorRequest(List.of(new AdvisorMessage("safe")), null, null)))
                .isInstanceOf(AdvisorNotConnectedException.class);
    }

    private void respond(String path, int status, String body) {
        server.createContext(path, exchange -> {
            byte[] bytes = body.getBytes(java.nio.charset.StandardCharsets.UTF_8);
            exchange.getResponseHeaders().add("Content-Type", "application/json");
            exchange.sendResponseHeaders(status, bytes.length); exchange.getResponseBody().write(bytes); exchange.close();
        });
    }
}
