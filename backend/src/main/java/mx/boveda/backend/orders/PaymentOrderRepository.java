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

    @Query("select o from PaymentOrder o join fetch o.supplier where o.id = :id and o.organizationId = :organizationId")
    Optional<PaymentOrder> findWithSupplierById(@Param("id") UUID id, @Param("organizationId") UUID organizationId);

    @Query("select o from PaymentOrder o join fetch o.supplier where o.organizationId = :organizationId "
            + "order by o.createdAt desc, o.id desc")
    List<PaymentOrder> findAllNewestFirst(@Param("organizationId") UUID organizationId);

    /** Reclamo atómico: solo una solicitud gana la orden pending. 0 filas = alguien se adelantó. */
    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query("update PaymentOrder o set o.status = :to, o.reviewAttemptId = :attempt, o.updatedAt = :now "
            + "where o.id = :id and o.organizationId = :organizationId and o.status = :from")
    int claim(@Param("id") UUID id, @Param("organizationId") UUID organizationId,
              @Param("from") OrderStatus from, @Param("to") OrderStatus to,
              @Param("attempt") UUID attempt, @Param("now") Instant now);

    /** Cierra el intento: solo el dueño del intento, y solo si sigue en review_in_progress, lo resuelve. */
    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query("update PaymentOrder o set o.status = :to, o.updatedAt = :now "
            + "where o.id = :id and o.organizationId = :organizationId "
            + "and o.reviewAttemptId = :attempt and o.status = :from")
    int completeAttempt(@Param("id") UUID id, @Param("organizationId") UUID organizationId,
                        @Param("attempt") UUID attempt, @Param("from") OrderStatus from,
                        @Param("to") OrderStatus to, @Param("now") Instant now);

    interface StaleOrderRef {
        UUID getId();
        UUID getOrganizationId();
    }

    @Query("select o.id as id, o.organizationId as organizationId from PaymentOrder o "
            + "where o.status = :status and o.updatedAt < :cutoff")
    List<StaleOrderRef> findStaleOrders(@Param("status") OrderStatus status, @Param("cutoff") Instant cutoff);

    /** Órdenes pendientes del proveedor que ya no coinciden con el destino recién aprobado. */
    @Query("select o from PaymentOrder o where o.supplier.id = :supplierId "
            + "and o.organizationId = :organizationId and o.status = :status "
            + "and lower(o.requestedDestination) <> lower(:destination)")
    List<PaymentOrder> findPendingDestinationMismatches(@Param("supplierId") UUID supplierId,
                                                        @Param("organizationId") UUID organizationId,
                                                        @Param("status") OrderStatus status,
                                                        @Param("destination") String destination);

    /** Recuperación: solo pasa a review_unconfirmed si sigue en curso y sigue vencida. */
    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query("update PaymentOrder o set o.status = :to, o.updatedAt = :now "
            + "where o.id = :id and o.organizationId = :organizationId "
            + "and o.status = :from and o.updatedAt < :cutoff")
    int expireAttempt(@Param("id") UUID id, @Param("organizationId") UUID organizationId,
                      @Param("from") OrderStatus from, @Param("to") OrderStatus to,
                      @Param("cutoff") Instant cutoff, @Param("now") Instant now);

    /** Mueve la orden de un estado a otro con el motivo dado (rechazo, bloqueo). */
    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query("update PaymentOrder o set o.status = :to, o.reason = :reason, o.updatedAt = :now "
            + "where o.id = :id and o.organizationId = :organizationId and o.status = :from")
    int transition(@Param("id") UUID id, @Param("organizationId") UUID organizationId,
                   @Param("from") OrderStatus from, @Param("to") OrderStatus to,
                   @Param("reason") String reason, @Param("now") Instant now);
}
