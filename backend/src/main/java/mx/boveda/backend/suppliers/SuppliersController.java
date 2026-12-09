package mx.boveda.backend.suppliers;

import java.util.List;
import java.util.UUID;
import org.springframework.data.domain.Sort;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/suppliers")
public class SuppliersController {
    private final SupplierRepository suppliers;

    public SuppliersController(SupplierRepository suppliers) {
        this.suppliers = suppliers;
    }

    @GetMapping
    public SupplierList list() {
        return new SupplierList(suppliers.findAll(Sort.by(Sort.Direction.ASC, "name")).stream()
                .map(s -> new SupplierItem(s.getId(), s.getName(), s.getNetwork(), s.getAsset(),
                        s.getRegisteredDestination())).toList());
    }

    public record SupplierList(List<SupplierItem> items) {}
    public record SupplierItem(UUID id, String name, String network, String asset, String registeredDestination) {}
}
