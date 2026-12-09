package mx.boveda.backend.orders;

import com.fasterxml.jackson.annotation.JsonInclude;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/** Orden tal como la expone la API. events solo aparece en el detalle (null en listas y errores). */
public record OrderResponse(
        UUID id,
        SupplierRef supplier,
        String amount,
        String network,
        String asset,
        String requestedDestination,
        String registeredDestinationSnapshot,
        OrderStatus status,
        String reason,
        UUID reviewAttemptId,
        Instant createdAt,
        Instant updatedAt,
        @JsonInclude(JsonInclude.Include.NON_NULL) List<EventResponse> events) {

    public record SupplierRef(UUID id, String name) {
    }

    static OrderResponse from(PaymentOrder o, List<OrderEvent> history) {
        return new OrderResponse(o.getId(), new SupplierRef(o.getSupplier().getId(), o.getSupplier().getName()),
                OrderRules.normalizeAmount(o.getAmount()).toPlainString(), o.getNetwork(), o.getAsset(),
                o.getRequestedDestination(), o.getRegisteredDestinationSnapshot(), o.getStatus(), o.getReason(),
                o.getReviewAttemptId(), o.getCreatedAt(), o.getUpdatedAt(),
                history == null ? null : history.stream().map(EventResponse::from).toList());
    }
}
