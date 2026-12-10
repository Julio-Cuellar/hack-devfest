package mx.boveda.backend.suppliers;

import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface SupplierEventRepository extends JpaRepository<SupplierEvent, UUID> {

    /** Eventos de un proveedor; el servicio los ordena por fecha con desempate estable. */
    @Query("select e from SupplierEvent e where e.supplier.id = :supplierId "
            + "and e.supplier.organizationId = :organizationId")
    List<SupplierEvent> findBySupplierId(@Param("supplierId") UUID supplierId,
                                         @Param("organizationId") UUID organizationId);
}
