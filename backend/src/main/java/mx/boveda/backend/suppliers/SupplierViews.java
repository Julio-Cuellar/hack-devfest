package mx.boveda.backend.suppliers;

import java.util.Comparator;
import java.util.List;
import mx.boveda.backend.suppliers.SupplierResponses.ChangeResponse;
import mx.boveda.backend.suppliers.SupplierResponses.EventResponse;
import mx.boveda.backend.suppliers.SupplierResponses.SupplierDetailResponse;
import mx.boveda.backend.suppliers.SupplierResponses.SupplierResponse;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/** Arma las respuestas de proveedor leyendo siempre de la base. Lo usan los controladores de proveedores y de cambios. */
@Component
public class SupplierViews {

    private final SupplierEventRepository events;
    private final SupplierDestinationChangeRepository changes;

    public SupplierViews(SupplierEventRepository events, SupplierDestinationChangeRepository changes) {
        this.events = events;
        this.changes = changes;
    }

    @Transactional(readOnly = true)
    public SupplierResponse summary(Supplier s) {
        ChangeResponse pending = changes.findPendingBySupplierId(s.getId(), s.getOrganizationId()).map(ChangeResponse::from).orElse(null);
        return new SupplierResponse(s.getId(), s.getName(), s.getNetwork(), s.getAsset(), s.getRegisteredDestination(),
                s.getStatus(), s.getCreatedAt(), pending);
    }

    /** Eventos del más antiguo al más reciente; solicitudes de la más reciente a la más antigua. */
    @Transactional(readOnly = true)
    public SupplierDetailResponse detail(Supplier s) {
        ChangeResponse pending = changes.findPendingBySupplierId(s.getId(), s.getOrganizationId()).map(ChangeResponse::from).orElse(null);
        List<EventResponse> history = events.findBySupplierId(s.getId(), s.getOrganizationId()).stream()
                .sorted(Comparator.comparing(SupplierEvent::getCreatedAt).thenComparing(SupplierEvent::getId))
                .map(EventResponse::from).toList();
        List<ChangeResponse> requested = changes.findBySupplierId(s.getId(), s.getOrganizationId()).stream()
                .sorted(Comparator.comparing(SupplierDestinationChange::getCreatedAt).reversed()
                        .thenComparing(SupplierDestinationChange::getId))
                .map(ChangeResponse::from).toList();
        return new SupplierDetailResponse(s.getId(), s.getName(), s.getNetwork(), s.getAsset(),
                s.getRegisteredDestination(), s.getStatus(), s.getCreatedAt(), pending, history, requested);
    }
}
