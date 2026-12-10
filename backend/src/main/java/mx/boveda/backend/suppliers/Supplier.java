package mx.boveda.backend.suppliers;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;
import mx.boveda.backend.tenancy.Organization;

/** Proveedor del catálogo ficticio. La red, el activo y el destino registrado salen de aquí. */
@Entity
@Table(name = "suppliers")
public class Supplier {

    @Id
    private UUID id;

    @Column(name = "organization_id", nullable = false)
    private UUID organizationId;

    @Column(nullable = false)
    private String name;

    @Column(nullable = false)
    private String network;

    @Column(nullable = false)
    private String asset;

    @Column(name = "registered_destination", nullable = false)
    private String registeredDestination;

    /** Valor por defecto en la base: las filas anteriores a la verificación quedan como verificadas. */
    @Column(nullable = false, columnDefinition = "varchar(32) not null default 'verified'")
    private SupplierStatus status = SupplierStatus.VERIFIED;

    @Column(name = "created_at", nullable = false, columnDefinition = "timestamptz not null default now()")
    private Instant createdAt = Instant.now();

    protected Supplier() {
    }

    /** Proveedor ya verificado (catálogo semilla y pruebas anteriores a la verificación). */
    public Supplier(UUID id, String name, String network, String asset, String registeredDestination) {
        this(id, Organization.DEMO_ID, name, network, asset, registeredDestination, SupplierStatus.VERIFIED);
    }

    public Supplier(UUID id, String name, String network, String asset, String registeredDestination,
                    SupplierStatus status) {
        this(id, Organization.DEMO_ID, name, network, asset, registeredDestination, status);
    }

    public Supplier(UUID id, UUID organizationId, String name, String network, String asset,
                    String registeredDestination, SupplierStatus status) {
        this.id = id;
        this.organizationId = organizationId;
        this.name = name;
        this.network = network;
        this.asset = asset;
        this.registeredDestination = registeredDestination;
        this.status = status;
        this.createdAt = Instant.now();
    }

    public UUID getId() { return id; }
    public UUID getOrganizationId() { return organizationId; }
    public String getName() { return name; }
    public String getNetwork() { return network; }
    public String getAsset() { return asset; }
    public String getRegisteredDestination() { return registeredDestination; }
    public SupplierStatus getStatus() { return status; }
    public Instant getCreatedAt() { return createdAt; }

    public void setStatus(SupplierStatus status) { this.status = status; }
    public void setRegisteredDestination(String registeredDestination) { this.registeredDestination = registeredDestination; }
}
