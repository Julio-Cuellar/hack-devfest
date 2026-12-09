package mx.boveda.backend.tangem;

import com.fasterxml.jackson.annotation.JsonValue;
import java.math.BigDecimal;
import java.util.UUID;

/**
 * Puerto hacia Tangem. El dominio de órdenes solo conoce esta interfaz.
 * Las implementaciones (unavailable, simulated, real) viven en este paquete y se eligen con TANGEM_MODE.
 * Una orden bloqueada o con el destino alterado NUNCA debe llegar a requestReview.
 */
public interface TangemGateway {

    /** Estado de la conexión. Para el modo unavailable, no_connected. */
    IntegrationStatus status();

    /**
     * Solicita la revisión. Se invoca fuera de cualquier transacción de base de datos.
     * Nunca lanza para fallos esperados: devuelve Failed o Uncertain.
     */
    ReviewResult requestReview(ReviewRequest request);

    enum Connection {
        NOT_CONNECTED("not_connected"),
        SIMULATED("simulated"),
        CONNECTED("connected");

        private final String value;

        Connection(String value) {
            this.value = value;
        }

        @JsonValue
        public String value() {
            return value;
        }
    }

    /** Respuesta de GET /api/integration/tangem. operation: review_request o read_only. */
    record IntegrationStatus(Connection status, String label, String operation, String network) {
    }

    /** Datos persistidos de la orden. El servidor nunca usa datos que vengan del cliente en la revisión. */
    record ReviewRequest(UUID orderId, UUID attemptId, String network, String asset, BigDecimal amount,
                         String destination) {
    }

    sealed interface ReviewResult {
        IntegrationMode mode();

        /** Tangem confirmó que creó la solicitud. */
        record Confirmed(String reference, IntegrationMode mode) implements ReviewResult {
        }

        /** Solo se aceptó una consulta; no se creó ninguna solicitud. */
        record ReadOnly(String detail, IntegrationMode mode) implements ReviewResult {
        }

        /** Fallo confirmado: se sabe que no se creó la solicitud. */
        record Failed(String reason, IntegrationMode mode) implements ReviewResult {
        }

        /** No se puede afirmar si la solicitud existe (timeout tras enviar, respuesta ilegible). */
        record Uncertain(String detail, IntegrationMode mode) implements ReviewResult {
        }
    }
}
