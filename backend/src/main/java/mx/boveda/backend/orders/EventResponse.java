package mx.boveda.backend.orders;

import java.time.Instant;
import java.util.UUID;
import mx.boveda.backend.tangem.IntegrationMode;

/** Evento del historial tal como lo expone la API. */
public record EventResponse(UUID id, EventType type, String reason, String integrationReference,
                            IntegrationMode integrationMode, Instant createdAt) {

    static EventResponse from(OrderEvent e) {
        return new EventResponse(e.getId(), e.getType(), e.getReason(), e.getIntegrationReference(),
                e.getIntegrationMode(), e.getCreatedAt());
    }
}
