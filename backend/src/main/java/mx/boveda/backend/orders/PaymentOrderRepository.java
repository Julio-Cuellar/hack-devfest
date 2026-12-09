package mx.boveda.backend.orders;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/**
 * Las transiciones de estado son UPDATE condicionales: el WHERE es la guarda y el número de filas afectadas
 * dice si la transición ocurrió (1) o si alguien se adelantó (0). Todas limpian el contexto de persistencia.
 */
public interface PaymentOrderRepository extends JpaRepository<PaymentOrder, UUID> {

    @Query("select o from PaymentOrder o join fetch o.supplier where o.id = :id")
    Optional<PaymentOrder> findWithSupplierById(@Param("id") UUID id);

    @Query("select o from PaymentOrder o join fetch o.supplier order by o.createdAt desc, o.id desc")
    List<PaymentOrder> findAllNewestFirst();

    /** Mueve la orden de un estado a otro con el motivo dado (rechazo, bloqueo). */
    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query("update PaymentOrder o set o.status = :to, o.reason = :reason, o.updatedAt = :now "
            + "where o.id = :id and o.status = :from")
    int transition(@Param("id") UUID id, @Param("from") OrderStatus from, @Param("to") OrderStatus to,
                   @Param("reason") String reason, @Param("now") Instant now);
}
