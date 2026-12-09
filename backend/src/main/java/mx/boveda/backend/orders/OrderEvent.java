package mx.boveda.backend.orders;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;
import mx.boveda.backend.tangem.IntegrationMode;

/** Historial de la orden. Cada cambio de estado deja una fila, escrita en la misma transacción que el cambio. */
@Entity
@Table(name = "order_events")
public class OrderEvent {

    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "order_id", nullable = false)
    private PaymentOrder order;

    @Column(nullable = false)
    private EventType type;

    private String reason;

    @Column(name = "integration_reference")
    private String integrationReference;

    /** Extensión propuesta a SPEC-001: permite etiquetar la simulación en el historial. */
    @Column(name = "integration_mode")
    private IntegrationMode integrationMode;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected OrderEvent() {
    }

    public OrderEvent(PaymentOrder order, EventType type, String reason, String integrationReference,
                      IntegrationMode integrationMode) {
        this.id = UUID.randomUUID();
        this.order = order;
        this.type = type;
        this.reason = reason;
        this.integrationReference = integrationReference;
        this.integrationMode = integrationMode;
        this.createdAt = Instant.now();
    }

    public UUID getId() { return id; }
    public PaymentOrder getOrder() { return order; }
    public EventType getType() { return type; }
    public String getReason() { return reason; }
    public String getIntegrationReference() { return integrationReference; }
    public IntegrationMode getIntegrationMode() { return integrationMode; }
    public Instant getCreatedAt() { return createdAt; }
}
