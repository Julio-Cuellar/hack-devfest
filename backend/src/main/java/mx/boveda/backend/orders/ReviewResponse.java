package mx.boveda.backend.orders;

import com.fasterxml.jackson.annotation.JsonInclude;
import mx.boveda.backend.tangem.IntegrationMode;

/** Respuesta de POST /api/orders/{id}/review. result solo aparece si hay detalle que mostrar. */
public record ReviewResponse(OrderResponse order, String outcome,
                             @JsonInclude(JsonInclude.Include.NON_NULL) String result, Integration integration) {

    public record Integration(String mode, String label) {
        static Integration of(IntegrationMode mode) {
            return new Integration(mode.value(), mode.label());
        }
    }
}
