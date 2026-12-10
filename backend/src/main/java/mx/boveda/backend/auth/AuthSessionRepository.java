package mx.boveda.backend.auth;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface AuthSessionRepository extends JpaRepository<AuthSession, UUID> {

    /** Carga el usuario junto con la sesión (open-in-view está apagado). */
    @EntityGraph(attributePaths = "user")
    Optional<AuthSession> findByTokenHash(String tokenHash);

    /** Revoca de forma atómica; devuelve 0 si ya estaba revocada. */
    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query("update AuthSession s set s.revokedAt = :now where s.id = :id and s.revokedAt is null")
    int revoke(@Param("id") UUID id, @Param("now") Instant now);

    /** Limpieza de sesiones vencidas antes de [cutoff]. */
    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query("delete from AuthSession s where s.expiresAt < :cutoff")
    int deleteExpiredBefore(@Param("cutoff") Instant cutoff);
}
