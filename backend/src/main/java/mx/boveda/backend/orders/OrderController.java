package mx.boveda.backend.orders;

import java.util.List;
import java.util.Map;
import java.util.UUID;
import mx.boveda.backend.common.ApiException;
import mx.boveda.backend.security.CurrentTenant;
import mx.boveda.backend.tenancy.Permission;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** API de órdenes (SPEC-001). Los permisos por rol se declaran con @PreAuthorize en cada ruta. */
@RestController
@RequestMapping("/api/orders")
public class OrderController {

    private final OrderService service;
    private final OrderReviewService reviewService;

    public OrderController(OrderService service, OrderReviewService reviewService) {
        this.service = service;
        this.reviewService = reviewService;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasAnyRole('OWNER', 'ACCOUNTANT')")
    public OrderResponse create(@RequestBody(required = false) CreateOrderRequest request) {
        CurrentTenant.require(Permission.ORDERS_CREATE);
        return service.create(request == null ? new CreateOrderRequest(null, null, null) : request);
    }

    @GetMapping
    public Map<String, List<OrderResponse>> list() {
        CurrentTenant.require(Permission.ORDERS_READ);
        return Map.of("items", service.list());
    }

    @GetMapping("/{id}")
    public OrderResponse detail(@PathVariable String id) {
        CurrentTenant.require(Permission.ORDERS_READ);
        return service.detail(parseId(id));
    }

    @PostMapping("/{id}/reject")
    @PreAuthorize("hasRole('OWNER')")
    public OrderResponse reject(@PathVariable String id, @RequestBody(required = false) RejectOrderRequest request) {
        return service.reject(parseId(id), request == null ? null : request.reason());
    }

    @PostMapping("/{id}/review")
    @PreAuthorize("hasRole('OWNER')")
    public ReviewResponse review(@PathVariable String id) {
        return reviewService.review(parseId(id));
    }

    /** Un id que no es UUID no puede existir: se responde 404 con el formato único de error. */
    static UUID parseId(String raw) {
        try {
            return UUID.fromString(raw);
        } catch (IllegalArgumentException e) {
            throw OrderService.orderNotFound();
        }
    }
}
