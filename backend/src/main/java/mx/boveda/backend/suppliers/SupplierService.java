package mx.boveda.backend.suppliers;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import mx.boveda.backend.common.ApiException;
import mx.boveda.backend.common.FieldError;
import mx.boveda.backend.orders.OrderRules;
import mx.boveda.backend.suppliers.SupplierResponses.SupplierDetailResponse;
import mx.boveda.backend.suppliers.SupplierResponses.SupplierResponse;
import org.springframework.data.domain.Sort;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class SupplierService {
    private static final String INVALID_DATA = "Hay datos inválidos.";
    private final SupplierRepository suppliers;
    private final SupplierEventRepository events;
    private final SupplierViews views;
    private final JdbcTemplate jdbc;

    public SupplierService(SupplierRepository suppliers, SupplierEventRepository events, SupplierViews views,
                           JdbcTemplate jdbc) {
        this.suppliers = suppliers;
        this.events = events;
        this.views = views;
        this.jdbc = jdbc;
    }

    @Transactional(readOnly = true)
    public List<SupplierResponse> list() {
        return suppliers.findAll(Sort.by(Sort.Direction.ASC, "name")).stream().map(views::summary).toList();
    }

    @Transactional(readOnly = true)
    public SupplierDetailResponse get(UUID id) {
        return views.detail(find(id));
    }

    @Transactional(readOnly = true)
    public boolean exists(UUID id) { return suppliers.existsById(id); }

    @Transactional
    public SupplierDetailResponse create(CreateSupplierRequest request) {
        String name = request.name() == null ? "" : request.name().trim();
        List<FieldError> errors = validateCreate(request, name);
        if (!errors.isEmpty()) throw ApiException.validation(INVALID_DATA, errors);
        // Transaction-scoped, cross-instance lock; it remains held until the insert commits.
        jdbc.query("select pg_advisory_xact_lock(hashtext(lower(?)))", result -> {
            if (result.next()) result.getObject(1);
            return null;
        }, name);
        if (suppliers.existsByNameIgnoringCase(name)) {
            throw ApiException.validation(INVALID_DATA,
                    List.of(new FieldError("name", "Ya existe un proveedor con ese nombre.")));
        }
        Supplier supplier = suppliers.save(new Supplier(UUID.randomUUID(), name, request.network().trim(),
                request.asset().trim(), request.registeredDestination().trim(), SupplierStatus.PENDING_VERIFICATION));
        events.save(new SupplierEvent(supplier, SupplierEventType.SUPPLIER_CREATED, null, null));
        return views.detail(supplier);
    }

    @Transactional
    public SupplierDetailResponse verify(UUID id) {
        return transition(id, SupplierStatus.VERIFIED, SupplierEventType.SUPPLIER_VERIFIED, null);
    }

    @Transactional
    public SupplierDetailResponse reject(UUID id, String rawReason) {
        String reason = rawReason == null ? "" : rawReason.trim();
        if (reason.isEmpty() || reason.length() > 255) {
            throw ApiException.validation(INVALID_DATA, List.of(new FieldError("reason",
                    reason.isEmpty() ? "El motivo es obligatorio." : "El motivo no puede pasar de 255 caracteres.")));
        }
        return transition(id, SupplierStatus.REJECTED, SupplierEventType.SUPPLIER_REJECTED, reason);
    }

    /** Crea una fila determinista de catálogo y deja el mismo historial que produciría la API. */
    @Transactional
    public Supplier seed(UUID id, String name, String network, String asset, String destination,
                         SupplierStatus finalStatus) {
        Supplier supplier = suppliers.findById(id).orElse(null);
        List<SupplierEvent> history = supplier == null ? List.of() : events.findBySupplierId(id);
        if (supplier == null) {
            supplier = suppliers.save(new Supplier(id, name, network, asset, destination,
                    SupplierStatus.PENDING_VERIFICATION));
        }
        if (history.stream().noneMatch(event -> event.getType() == SupplierEventType.SUPPLIER_CREATED)) {
            events.save(new SupplierEvent(supplier, SupplierEventType.SUPPLIER_CREATED, null, null));
        }
        if (supplier.getStatus() != finalStatus) {
            supplier.setStatus(finalStatus);
            supplier = suppliers.save(supplier);
        }
        if (finalStatus == SupplierStatus.VERIFIED
                && history.stream().noneMatch(event -> event.getType() == SupplierEventType.SUPPLIER_VERIFIED)) {
            events.save(new SupplierEvent(supplier, SupplierEventType.SUPPLIER_VERIFIED, null, null));
        }
        return supplier;
    }

    private SupplierDetailResponse transition(UUID id, SupplierStatus status, SupplierEventType eventType, String reason) {
        int updated = suppliers.transitionPending(id, status);
        if (updated == 0) {
            if (!suppliers.existsById(id)) throw notFound();
            throw ApiException.invalidState("Solo se puede cambiar el estado de un proveedor pendiente de verificación.", null);
        }
        Supplier supplier = find(id);
        events.save(new SupplierEvent(supplier, eventType, reason, null));
        return views.detail(supplier);
    }

    private Supplier find(UUID id) {
        return suppliers.findById(id).orElseThrow(SupplierService::notFound);
    }

    private static ApiException notFound() { return ApiException.notFound("Proveedor no encontrado."); }

    private static List<FieldError> validateCreate(CreateSupplierRequest request, String name) {
        List<FieldError> errors = new ArrayList<>();
        if (name.length() < 2 || name.length() > 120 || !name.equals(name.trim())) {
            errors.add(new FieldError("name", "El nombre debe tener entre 2 y 120 caracteres sin espacios sobrantes."));
        }
        addTextError(errors, "network", request.network());
        addTextError(errors, "asset", request.asset());
        if (request.registeredDestination() == null
                || !OrderRules.EVM_ADDRESS.matcher(request.registeredDestination().trim()).matches()) {
            errors.add(new FieldError("registeredDestination",
                    "El destino debe ser una dirección EVM válida (0x y 40 caracteres hexadecimales)."));
        }
        return errors;
    }

    private static void addTextError(List<FieldError> errors, String field, String value) {
        if (value == null || value.trim().isEmpty() || value.trim().length() > 255) {
            errors.add(new FieldError(field, field.equals("network") ? "La red es obligatoria (máx. 255 caracteres)."
                    : "El activo es obligatorio (máx. 255 caracteres)."));
        }
    }
}
