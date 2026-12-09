package mx.boveda.backend.suppliers;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/** Lo mantiene el agente de cambio de cuenta: puede añadir consultas (por ejemplo el UPDATE condicional). */
public interface SupplierDestinationChangeRepository extends JpaRepository<SupplierDestinationChange, UUID> {

    /** Todas las solicitudes de un proveedor; el servicio las ordena por fecha. */
    @Query("select c from SupplierDestinationChange c where c.supplier.id = :supplierId")
    List<SupplierDestinationChange> findBySupplierId(@Param("supplierId") UUID supplierId);

    @Query("select c from SupplierDestinationChange c where c.supplier.id = :supplierId and c.status = "
            + "mx.boveda.backend.suppliers.ChangeStatus.PENDING")
    Optional<SupplierDestinationChange> findPendingBySupplierId(@Param("supplierId") UUID supplierId);
}
