package mx.boveda.backend.team;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface TeamInvitationRepository extends JpaRepository<TeamInvitation, UUID> {

    @Query("select i from TeamInvitation i where i.codeHash = :hash")
    Optional<TeamInvitation> findByCodeHash(@Param("hash") String hash);

    @Query("select i from TeamInvitation i where i.organizationId = :organizationId order by i.createdAt desc")
    List<TeamInvitation> findByOrganization(@Param("organizationId") UUID organizationId);
}
