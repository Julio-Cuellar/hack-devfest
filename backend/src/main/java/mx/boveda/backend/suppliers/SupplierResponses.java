package mx.boveda.backend.suppliers;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

/** Formas JSON de proveedores, historial y cambios de cuenta (contrato: docs/integracion/contrato-proveedores-asesor.md). */
public final class SupplierResponses {

    private SupplierResponses() {
    }

    public record ChangeResponse(UUID id, String previousDestination, String newDestination, String reason,
                                 ChangeStatus status, String decisionReason, Instant createdAt, Instant decidedAt) {
        public static ChangeResponse from(SupplierDestinationChange c) {
            return c == null ? null : new ChangeResponse(c.getId(), c.getPreviousDestination(), c.getNewDestination(),
                    c.getReason(), c.getStatus(), c.getDecisionReason(), c.getCreatedAt(), c.getDecidedAt());
        }
    }

    public record EventResponse(UUID id, SupplierEventType type, String reason, UUID changeId, Instant createdAt) {
        public static EventResponse from(SupplierEvent e) {
            return new EventResponse(e.getId(), e.getType(), e.getReason(), e.getChangeId(), e.getCreatedAt());
        }
    }

    /** Elemento de la lista: proveedor con la solicitud pendiente, si la hay. */
    public record SupplierResponse(UUID id, String name, String network, String asset, String registeredDestination,
                                   SupplierStatus status, Instant createdAt, ChangeResponse pendingChange) {
    }

    /** Detalle: los mismos campos que SupplierResponse más historial y solicitudes de cambio. */
    public record SupplierDetailResponse(UUID id, String name, String network, String asset,
                                         String registeredDestination, SupplierStatus status, Instant createdAt,
                                         ChangeResponse pendingChange, List<EventResponse> events,
                                         List<ChangeResponse> destinationChanges) {
    }

    /** Respuesta de aprobar o rechazar un cambio de cuenta. */
    public record ChangeDecisionResponse(SupplierDetailResponse supplier, int blockedOrders) {
    }
}
