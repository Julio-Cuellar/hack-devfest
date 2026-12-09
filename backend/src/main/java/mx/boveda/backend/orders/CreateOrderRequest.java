package mx.boveda.backend.orders;

/** Cuerpo de POST /api/orders. Todo llega como texto para validar y reportar cada campo a mano. */
public record CreateOrderRequest(String supplierId, String amount, String requestedDestination) {
}
