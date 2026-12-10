package mx.boveda.backend.orders;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;
import mx.boveda.backend.suppliers.Supplier;

/**
 * Orden de pago. Los datos capturados son inmutables; solo cambian status, reason, reviewAttemptId y updatedAt,
 * y únicamente mediante actualizaciones condicionales en PaymentOrderRepository.
 */
@Entity
@Table(name = "payment_orders")
public class PaymentOrder {

    @Id
    private UUID id;

    @Column(name = "organization_id", nullable = false)
    private UUID organizationId;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "supplier_id", nullable = false)
    private Supplier supplier;

    @Column(nullable = false, precision = 38, scale = 18)
    private BigDecimal amount;

    @Column(nullable = false)
    private String network;

    @Column(nullable = false)
    private String asset;

    @Column(name = "requested_destination", nullable = false)
    private String requestedDestination;

    @Column(name = "registered_destination_snapshot", nullable = false)
    private String registeredDestinationSnapshot;

    @Column(nullable = false)
    private OrderStatus status;

    private String reason;

    @Column(name = "review_attempt_id")
    private UUID reviewAttemptId;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected PaymentOrder() {
    }

    public PaymentOrder(Supplier supplier, BigDecimal amount, String requestedDestination, OrderStatus status,
                        String reason) {
        Instant now = Instant.now();
        this.id = UUID.randomUUID();
        this.supplier = supplier;
        this.organizationId = supplier.getOrganizationId();
        this.amount = amount;
        this.network = supplier.getNetwork();
        this.asset = supplier.getAsset();
        this.requestedDestination = requestedDestination;
        this.registeredDestinationSnapshot = supplier.getRegisteredDestination();
        this.status = status;
        this.reason = reason;
        this.createdAt = now;
        this.updatedAt = now;
    }

    public UUID getId() { return id; }
    public UUID getOrganizationId() { return organizationId; }
    public Supplier getSupplier() { return supplier; }
    public BigDecimal getAmount() { return amount; }
    public String getNetwork() { return network; }
    public String getAsset() { return asset; }
    public String getRequestedDestination() { return requestedDestination; }
    public String getRegisteredDestinationSnapshot() { return registeredDestinationSnapshot; }
    public OrderStatus getStatus() { return status; }
    public String getReason() { return reason; }
    public UUID getReviewAttemptId() { return reviewAttemptId; }
    public Instant getCreatedAt() { return createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }
}
