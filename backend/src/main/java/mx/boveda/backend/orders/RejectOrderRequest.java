package mx.boveda.backend.orders;

/** Cuerpo de POST /api/orders/{id}/reject. */
public record RejectOrderRequest(String reason) {
}
