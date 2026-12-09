package mx.boveda.backend.suppliers;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

/** Historial del proveedor. Cada cambio deja una fila, escrita en la misma transacción que el cambio. */
@Entity
@Table(name = "supplier_events")
public class SupplierEvent {

    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "supplier_id", nullable = false)
    private Supplier supplier;

    @Column(nullable = false)
    private SupplierEventType type;

    private String reason;

    /** Solicitud de cambio de cuenta a la que se refiere el evento, si aplica. */
    @Column(name = "change_id")
    private UUID changeId;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected SupplierEvent() {
    }

    public SupplierEvent(Supplier supplier, SupplierEventType type, String reason, UUID changeId) {
        this.id = UUID.randomUUID();
        this.supplier = supplier;
        this.type = type;
        this.reason = reason;
        this.changeId = changeId;
        this.createdAt = Instant.now();
    }

    public UUID getId() { return id; }
    public Supplier getSupplier() { return supplier; }
    public SupplierEventType getType() { return type; }
    public String getReason() { return reason; }
    public UUID getChangeId() { return changeId; }
    public Instant getCreatedAt() { return createdAt; }
}
