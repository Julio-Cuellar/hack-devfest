package mx.boveda.backend.tenancy;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

/** Empresa (tenant) de la plataforma. Registrar un dueño crea una; sus contadores pertenecen a ella. */
@Entity
@Table(name = "organizations")
public class Organization {

    /** Organización de los datos anteriores a la multiempresa y de los tokens demo. */
    public static final UUID DEMO_ID = UUID.fromString("00000000-0000-0000-0000-00000000d3a0");
    public static final String DEMO_NAME = "Organización demo";

    @Id
    private UUID id;

    @Column(nullable = false, length = 120)
    private String name;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected Organization() {
    }

    public Organization(String name) {
        this(UUID.randomUUID(), name);
    }

    public Organization(UUID id, String name) {
        this.id = id;
        this.name = name;
        this.createdAt = Instant.now();
    }

    public static Organization demo() {
        return new Organization(DEMO_ID, DEMO_NAME);
    }

    public UUID getId() { return id; }
    public String getName() { return name; }
    public Instant getCreatedAt() { return createdAt; }
}
