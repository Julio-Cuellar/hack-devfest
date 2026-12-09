package mx.boveda.backend.suppliers;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.util.UUID;

/** Proveedor del catálogo ficticio. La red, el activo y el destino registrado salen de aquí. */
@Entity
@Table(name = "suppliers")
public class Supplier {

    @Id
    private UUID id;

    @Column(nullable = false)
    private String name;

    @Column(nullable = false)
    private String network;

    @Column(nullable = false)
    private String asset;

    @Column(name = "registered_destination", nullable = false)
    private String registeredDestination;

    protected Supplier() {
    }

    public Supplier(UUID id, String name, String network, String asset, String registeredDestination) {
        this.id = id;
        this.name = name;
        this.network = network;
        this.asset = asset;
        this.registeredDestination = registeredDestination;
    }

    public UUID getId() { return id; }
    public String getName() { return name; }
    public String getNetwork() { return network; }
    public String getAsset() { return asset; }
    public String getRegisteredDestination() { return registeredDestination; }
}
