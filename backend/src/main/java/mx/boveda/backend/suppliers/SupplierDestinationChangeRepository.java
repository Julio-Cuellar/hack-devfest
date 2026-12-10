package mx.boveda.backend.suppliers;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/** Lo mantiene el agente de cambio de cuenta: puede añadir consultas (por ejemplo el UPDATE condicional). */
public interface SupplierDestinationChangeRepository extends JpaRepository<SupplierDestinationChange, UUID> {

    /** Todas las solicitudes de un proveedor; el servicio las ordena por fecha. */
    @Query("select c from SupplierDestinationChange c where c.supplier.id = :supplierId "
            + "and c.supplier.organizationId = :organizationId")
    List<SupplierDestinationChange> findBySupplierId(@Param("supplierId") UUID supplierId,
                                                      @Param("organizationId") UUID organizationId);

    @Query("select c from SupplierDestinationChange c where c.supplier.id = :supplierId "
            + "and c.supplier.organizationId = :organizationId and c.status = "
            + "mx.boveda.backend.suppliers.ChangeStatus.PENDING")
    Optional<SupplierDestinationChange> findPendingBySupplierId(@Param("supplierId") UUID supplierId,
                                                                 @Param("organizationId") UUID organizationId);

    @Query("select c from SupplierDestinationChange c where c.id = :changeId "
            + "and c.supplier.id = :supplierId and c.supplier.organizationId = :organizationId")
    Optional<SupplierDestinationChange> findOwnedChange(@Param("changeId") UUID changeId,
            @Param("supplierId") UUID supplierId, @Param("organizationId") UUID organizationId);

    /** Serializa las solicitudes de cambio del mismo proveedor, incluso cuando todavía no hay fila pending. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select s from Supplier s where s.id = :supplierId and s.organizationId = :organizationId")
    Optional<Supplier> lockSupplier(@Param("supplierId") UUID supplierId,
                                    @Param("organizationId") UUID organizationId);

    /** Transición atómica: solo la primera decisión de una solicitud pendiente puede ganar. */
    @org.springframework.data.jpa.repository.Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query("update SupplierDestinationChange c set c.status = :status, c.decisionReason = :reason, c.decidedAt = :now "
            + "where c.id = :changeId and c.supplier.id = :supplierId "
            + "and c.supplier.organizationId = :organizationId and c.status = "
            + "mx.boveda.backend.suppliers.ChangeStatus.PENDING")
    int decidePending(@Param("changeId") UUID changeId, @Param("supplierId") UUID supplierId,
                      @Param("organizationId") UUID organizationId,
                      @Param("status") ChangeStatus status, @Param("reason") String reason,
                      @Param("now") java.time.Instant now);
}
