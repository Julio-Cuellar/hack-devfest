package mx.boveda.backend.demo;

import java.util.UUID;
import mx.boveda.backend.orders.CreateOrderRequest;
import mx.boveda.backend.orders.OrderService;
import mx.boveda.backend.suppliers.Supplier;
import mx.boveda.backend.suppliers.SupplierRepository;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

/**
 * Datos de demostración de SPEC-001: un proveedor ficticio y dos órdenes que solo difieren en el destino.
 * Las órdenes se crean con el mismo servicio que usa la API, de modo que A queda bloqueada por las reglas reales.
 * Idempotente: si el proveedor ya existe no hace nada. Red y activo son marcadores hasta confirmar el entorno de Tangem.
 */
@Component
@Profile("!test")
@ConditionalOnProperty(name = "boveda.seed.enabled", havingValue = "true", matchIfMissing = true)
public class DemoDataLoader implements ApplicationRunner {

    public static final UUID SUPPLIER_ID = UUID.fromString("33333333-3333-4333-8333-333333333301");
    static final String REGISTERED = "0x7A00000000000000000000000000000000000B01";
    static final String ALTERED = "0x7A00000000000000000000000000000000000BAD";
    static final String AMOUNT = "1500.00";

    private final SupplierRepository suppliers;
    private final OrderService orders;

    public DemoDataLoader(SupplierRepository suppliers, OrderService orders) {
        this.suppliers = suppliers;
        this.orders = orders;
    }

    @Override
    public void run(ApplicationArguments args) {
        if (suppliers.existsById(SUPPLIER_ID)) {
            return;
        }
        suppliers.save(new Supplier(SUPPLIER_ID, "Distribuidora Norte", "SEPOLIA", "USDC", REGISTERED));
        String supplier = SUPPLIER_ID.toString();
        orders.create(new CreateOrderRequest(supplier, AMOUNT, ALTERED));    // Orden A: destino alterado
        orders.create(new CreateOrderRequest(supplier, AMOUNT, REGISTERED)); // Orden B: destino coincide
    }
}
