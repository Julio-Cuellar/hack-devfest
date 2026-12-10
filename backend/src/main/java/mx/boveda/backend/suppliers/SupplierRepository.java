package mx.boveda.backend.suppliers;

import java.util.UUID;
import mx.boveda.backend.suppliers.SupplierStatus;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface SupplierRepository extends JpaRepository<Supplier, UUID> {

    @Query("select count(s) > 0 from Supplier s where lower(s.name) = lower(:name)")
    boolean existsByNameIgnoringCase(@Param("name") String name);

    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("update Supplier s set s.status = :status where s.id = :id and s.status = "
            + "mx.boveda.backend.suppliers.SupplierStatus.PENDING_VERIFICATION")
    int transitionPending(@Param("id") UUID id, @Param("status") SupplierStatus status);
}
