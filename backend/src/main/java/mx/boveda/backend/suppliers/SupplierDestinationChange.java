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

/**
 * Solicitud de cambio del destino registrado de un proveedor. La pide el contador y la decide el dueño.
 * Solo puede haber una pendiente por proveedor. El cambio de estado se hace con UPDATE condicional
 * (WHERE status = 'pending'), igual que el reclamo de revisión de las órdenes.
 */
@Entity
@Table(name = "supplier_destination_changes")
public class SupplierDestinationChange {

    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "supplier_id", nullable = false)
    private Supplier supplier;

    @Column(name = "previous_destination", nullable = false)
    private String previousDestination;

    @Column(name = "new_destination", nullable = false)
    private String newDestination;

    /** Motivo que da el contador al pedir el cambio. */
    @Column(nullable = false)
    private String reason;

    @Column(nullable = false)
    private ChangeStatus status;

    /** Motivo del dueño al rechazar; nulo si se aprobó o sigue pendiente. */
    @Column(name = "decision_reason")
    private String decisionReason;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "decided_at")
    private Instant decidedAt;

    protected SupplierDestinationChange() {
    }

    public SupplierDestinationChange(Supplier supplier, String newDestination, String reason) {
        this.id = UUID.randomUUID();
        this.supplier = supplier;
        this.previousDestination = supplier.getRegisteredDestination();
        this.newDestination = newDestination;
        this.reason = reason;
        this.status = ChangeStatus.PENDING;
        this.createdAt = Instant.now();
    }

    public UUID getId() { return id; }
    public Supplier getSupplier() { return supplier; }
    public String getPreviousDestination() { return previousDestination; }
    public String getNewDestination() { return newDestination; }
    public String getReason() { return reason; }
    public ChangeStatus getStatus() { return status; }
    public String getDecisionReason() { return decisionReason; }
    public Instant getCreatedAt() { return createdAt; }
    public Instant getDecidedAt() { return decidedAt; }
}
