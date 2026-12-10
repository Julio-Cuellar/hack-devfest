package mx.boveda.backend.suppliers;

import java.util.UUID;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface SupplierRepository extends JpaRepository<Supplier, UUID> {

    @Query("select count(s) > 0 from Supplier s where s.organizationId = :organizationId "
            + "and lower(s.name) = lower(:name)")
    boolean existsByNameIgnoringCase(@Param("organizationId") UUID organizationId, @Param("name") String name);

    List<Supplier> findAllByOrganizationIdOrderByNameAsc(UUID organizationId);

    Optional<Supplier> findByIdAndOrganizationId(UUID id, UUID organizationId);

    boolean existsByIdAndOrganizationId(UUID id, UUID organizationId);

    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("update Supplier s set s.status = :status where s.id = :id and s.organizationId = :organizationId and s.status = "
            + "mx.boveda.backend.suppliers.SupplierStatus.PENDING_VERIFICATION")
    int transitionPending(@Param("id") UUID id, @Param("organizationId") UUID organizationId,
                          @Param("status") SupplierStatus status);
}
