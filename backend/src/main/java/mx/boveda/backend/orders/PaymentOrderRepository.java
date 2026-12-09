package mx.boveda.backend.orders;

import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/** Las actualizaciones condicionales (reclamo atómico, rechazo, bloqueo) viven aquí. */
public interface PaymentOrderRepository extends JpaRepository<PaymentOrder, UUID> {

    @Query("select o from PaymentOrder o join fetch o.supplier where o.id = :id")
    Optional<PaymentOrder> findWithSupplierById(@Param("id") UUID id);
}
