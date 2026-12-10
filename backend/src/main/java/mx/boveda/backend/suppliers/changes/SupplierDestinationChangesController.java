package mx.boveda.backend.suppliers.changes;

import java.util.UUID;
import mx.boveda.backend.common.ApiException;
import mx.boveda.backend.security.CurrentTenant;
import mx.boveda.backend.tenancy.Permission;
import mx.boveda.backend.suppliers.SupplierResponses.ChangeDecisionResponse;
import mx.boveda.backend.suppliers.SupplierResponses.SupplierDetailResponse;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/suppliers/{id}/destination-changes")
public class SupplierDestinationChangesController {
    private final SupplierDestinationChangeService service;

    public SupplierDestinationChangesController(SupplierDestinationChangeService service) { this.service = service; }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasRole('ACCOUNTANT')")
    public SupplierDetailResponse request(@PathVariable String id,
            @RequestBody(required = false) RequestDestinationChange request) {
        CurrentTenant.require(Permission.CHANGES_REQUEST);
        return service.request(parseId(id), request);
    }

    @PostMapping("/{changeId}/approve")
    @PreAuthorize("hasRole('OWNER')")
    public ChangeDecisionResponse approve(@PathVariable String id, @PathVariable String changeId) {
        return service.approve(parseId(id), parseId(changeId));
    }

    @PostMapping("/{changeId}/reject")
    @PreAuthorize("hasRole('OWNER')")
    public ChangeDecisionResponse reject(@PathVariable String id, @PathVariable String changeId,
            @RequestBody(required = false) RejectDestinationChange request) {
        return service.reject(parseId(id), parseId(changeId), request);
    }

    private static UUID parseId(String raw) {
        try { return UUID.fromString(raw); }
        catch (IllegalArgumentException e) { throw ApiException.notFound("La solicitud no existe."); }
    }
}
