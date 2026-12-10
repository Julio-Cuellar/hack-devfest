package mx.boveda.backend.suppliers;

import java.util.List;
import java.util.UUID;
import mx.boveda.backend.common.ApiException;
import mx.boveda.backend.security.CurrentTenant;
import mx.boveda.backend.tenancy.Permission;
import mx.boveda.backend.suppliers.SupplierResponses.SupplierDetailResponse;
import mx.boveda.backend.suppliers.SupplierResponses.SupplierResponse;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/suppliers")
public class SuppliersController {
    private final SupplierService service;

    public SuppliersController(SupplierService service) { this.service = service; }

    @GetMapping
    public SupplierList list() { CurrentTenant.require(Permission.SUPPLIERS_READ); return new SupplierList(service.list()); }

    @GetMapping("/{id}")
    public SupplierDetailResponse get(@PathVariable String id) {
        CurrentTenant.require(Permission.SUPPLIERS_READ);
        return service.get(parseId(id));
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasAnyRole('OWNER', 'ACCOUNTANT')")
    public SupplierDetailResponse create(@RequestBody(required = false) CreateSupplierRequest request) {
        CurrentTenant.require(Permission.SUPPLIERS_CREATE);
        if (request == null) request = new CreateSupplierRequest(null, null, null, null);
        return service.create(request);
    }

    @PostMapping("/{id}/verify")
    @PreAuthorize("hasRole('OWNER')")
    public SupplierDetailResponse verify(@PathVariable String id) { return service.verify(parseId(id)); }

    @PostMapping("/{id}/reject")
    @PreAuthorize("hasRole('OWNER')")
    public SupplierDetailResponse reject(@PathVariable String id,
                                         @RequestBody(required = false) SupplierReasonRequest request) {
        return service.reject(parseId(id), request == null ? null : request.reason());
    }

    private static UUID parseId(String raw) {
        try { return UUID.fromString(raw); }
        catch (IllegalArgumentException exception) { throw ApiException.notFound("Proveedor no encontrado."); }
    }

    public record SupplierList(List<SupplierResponse> items) {}
}
