package mx.boveda.backend.orders;

import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

/** El agente de órdenes agrega aquí las actualizaciones condicionales (reclamo atómico, rechazo, bloqueo). */
public interface PaymentOrderRepository extends JpaRepository<PaymentOrder, UUID> {
}
