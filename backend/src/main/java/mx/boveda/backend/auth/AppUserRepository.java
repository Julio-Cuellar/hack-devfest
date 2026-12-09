package mx.boveda.backend.auth;

import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface AppUserRepository extends JpaRepository<AppUser, UUID> {

    /** El correo ya viene en minúsculas. */
    Optional<AppUser> findByEmail(String email);

    boolean existsByEmail(String email);
}
