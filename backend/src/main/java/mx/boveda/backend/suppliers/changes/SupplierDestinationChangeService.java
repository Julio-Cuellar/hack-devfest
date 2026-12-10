package mx.boveda.backend.suppliers.changes;

import java.time.Instant;
import java.util.List;
import java.util.UUID;
import mx.boveda.backend.common.ApiException;
import mx.boveda.backend.common.FieldError;
import mx.boveda.backend.orders.OrderRules;
import mx.boveda.backend.orders.SupplierChangeOrderBlocker;
import mx.boveda.backend.security.CurrentTenant;
import mx.boveda.backend.suppliers.ChangeStatus;
import mx.boveda.backend.suppliers.Supplier;
import mx.boveda.backend.suppliers.SupplierDestinationChange;
import mx.boveda.backend.suppliers.SupplierDestinationChangeRepository;
import mx.boveda.backend.suppliers.SupplierEvent;
import mx.boveda.backend.suppliers.SupplierEventRepository;
import mx.boveda.backend.suppliers.SupplierEventType;
import mx.boveda.backend.suppliers.SupplierRepository;
import mx.boveda.backend.suppliers.SupplierStatus;
import mx.boveda.backend.suppliers.SupplierViews;
import mx.boveda.backend.suppliers.SupplierResponses.ChangeDecisionResponse;
import mx.boveda.backend.suppliers.SupplierResponses.SupplierDetailResponse;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class SupplierDestinationChangeService {
    private static final String INVALID_DATA = "Hay datos inválidos.";
    private static final String PENDING_CHANGE = "Ya hay un cambio de cuenta pendiente.";
    private static final String UNVERIFIED = "Solo se puede cambiar la cuenta de un proveedor verificado.";
    private static final String RESOLVED = "La solicitud ya fue resuelta.";

    private final SupplierRepository suppliers;
    private final SupplierDestinationChangeRepository changes;
    private final SupplierEventRepository events;
    private final SupplierViews views;
    private final SupplierChangeOrderBlocker blocker;

    public SupplierDestinationChangeService(SupplierRepository suppliers, SupplierDestinationChangeRepository changes,
            SupplierEventRepository events, SupplierViews views, SupplierChangeOrderBlocker blocker) {
        this.suppliers = suppliers;
        this.changes = changes;
        this.events = events;
        this.views = views;
        this.blocker = blocker;
    }

    @Transactional
    public SupplierDetailResponse request(UUID supplierId, RequestDestinationChange request) {
        UUID organizationId = CurrentTenant.get().organizationId();
        Supplier supplier = changes.lockSupplier(supplierId, organizationId)
                .orElseThrow(() -> ApiException.notFound("El proveedor no existe."));
        ensureVerified(supplier);
        String destination = request == null ? null : request.newDestination();
        String reason = request == null ? null : request.reason();
        validateRequest(destination, reason, supplier);
        if (changes.findPendingBySupplierId(supplierId, organizationId).isPresent()) {
            throw ApiException.invalidState(PENDING_CHANGE, null);
        }
        SupplierDestinationChange change = changes.save(new SupplierDestinationChange(supplier, destination, reason));
        events.save(new SupplierEvent(supplier, SupplierEventType.DESTINATION_CHANGE_REQUESTED, reason, change.getId()));
        return views.detail(supplier);
    }

    @Transactional
    public ChangeDecisionResponse approve(UUID supplierId, UUID changeId) {
        UUID organizationId = CurrentTenant.get().organizationId();
        SupplierDestinationChange change = ownedChange(supplierId, changeId, organizationId);
        String newDestination = change.getNewDestination();
        int updated = changes.decidePending(changeId, supplierId, organizationId, ChangeStatus.APPROVED, null, Instant.now());
        if (updated == 0) throw resolvedOrNotFound(supplierId, changeId, organizationId);

        Supplier supplier = suppliers.findByIdAndOrganizationId(supplierId, organizationId)
                .orElseThrow(() -> ApiException.notFound("El proveedor no existe."));
        supplier.setRegisteredDestination(newDestination);
        suppliers.save(supplier);
        events.save(new SupplierEvent(supplier, SupplierEventType.DESTINATION_CHANGE_APPROVED, null, changeId));
        int blocked = blocker.blockPendingOrders(supplier, newDestination);
        return new ChangeDecisionResponse(views.detail(supplier), blocked);
    }

    @Transactional
    public ChangeDecisionResponse reject(UUID supplierId, UUID changeId, RejectDestinationChange request) {
        UUID organizationId = CurrentTenant.get().organizationId();
        ownedChange(supplierId, changeId, organizationId);
        String reason = request == null ? null : request.reason();
        validateReason(reason);
        int updated = changes.decidePending(changeId, supplierId, organizationId, ChangeStatus.REJECTED, reason, Instant.now());
        if (updated == 0) throw resolvedOrNotFound(supplierId, changeId, organizationId);
        Supplier supplier = suppliers.findByIdAndOrganizationId(supplierId, organizationId)
                .orElseThrow(() -> ApiException.notFound("El proveedor no existe."));
        events.save(new SupplierEvent(supplier, SupplierEventType.DESTINATION_CHANGE_REJECTED, reason, changeId));
        return new ChangeDecisionResponse(views.detail(supplier), 0);
    }

    private SupplierDestinationChange ownedChange(UUID supplierId, UUID changeId, UUID organizationId) {
        SupplierDestinationChange change = changes.findOwnedChange(changeId, supplierId, organizationId)
                .orElseThrow(() -> ApiException.notFound("La solicitud no existe."));
        return change;
    }

    private ApiException resolvedOrNotFound(UUID supplierId, UUID changeId, UUID organizationId) {
        SupplierDestinationChange change = changes.findOwnedChange(changeId, supplierId, organizationId)
                .orElseThrow(() -> ApiException.notFound("La solicitud no existe."));
        return ApiException.invalidState(RESOLVED, null);
    }

    private static void ensureVerified(Supplier supplier) {
        if (supplier.getStatus() != SupplierStatus.VERIFIED) throw ApiException.invalidState(UNVERIFIED, null);
    }

    private static void validateRequest(String destination, String reason, Supplier supplier) {
        java.util.ArrayList<FieldError> errors = new java.util.ArrayList<>();
        if (destination == null || !OrderRules.EVM_ADDRESS.matcher(destination).matches()) {
            errors.add(new FieldError("newDestination", "El destino debe ser una dirección EVM válida (0x y 40 caracteres hexadecimales)."));
        } else if (OrderRules.sameDestination(destination, supplier.getRegisteredDestination())) {
            errors.add(new FieldError("newDestination", "La cuenta nueva es igual a la registrada."));
        }
        if (reason == null || reason.isBlank()) {
            errors.add(new FieldError("reason", "El motivo es obligatorio."));
        } else if (reason.length() > OrderRules.MAX_TEXT_LENGTH) {
            errors.add(new FieldError("reason", "El motivo no puede pasar de 255 caracteres."));
        }
        if (!errors.isEmpty()) throw ApiException.validation(INVALID_DATA, errors);
    }

    private static void validateReason(String reason) {
        if (reason == null || reason.isBlank()) {
            throw ApiException.validation(INVALID_DATA, List.of(new FieldError("reason", "El motivo es obligatorio.")));
        }
        if (reason.length() > OrderRules.MAX_TEXT_LENGTH) {
            throw ApiException.validation(INVALID_DATA, List.of(new FieldError("reason", "El motivo no puede pasar de 255 caracteres.")));
        }
    }
}
