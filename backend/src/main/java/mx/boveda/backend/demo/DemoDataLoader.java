package mx.boveda.backend.demo;

import java.util.UUID;
import mx.boveda.backend.orders.CreateOrderRequest;
import mx.boveda.backend.orders.OrderService;
import mx.boveda.backend.suppliers.Supplier;
import mx.boveda.backend.suppliers.SupplierService;
import mx.boveda.backend.suppliers.SupplierStatus;
import mx.boveda.backend.tenancy.Organization;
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
    public static final UUID NEW_SUPPLIER_ID = UUID.fromString("33333333-3333-4333-8333-333333333302");
    // Mismos datos de ejemplo que el frontend (vectores públicos EIP-55 sin fondos). Red y activo son
    // rótulos hasta que la mesa técnica confirme el entorno de prueba de Tangem.
    static final String REGISTERED = "0x5aAeb6053F3E94C9b9A09f33669435E7Ef1BeAed";
    static final String NEW_REGISTERED = "0xfB6916095ca1df60bB79Ce92cE3Ea74c37c5d359";
    static final String ALTERED = "0x5aAeb6053F3E94C9b9A09f33669435E7Ef1BeAe9";
    static final String AMOUNT = "1250.00";
    static final String NETWORK = "EVM · red de prueba (por confirmar)";
    static final String ASSET = "USDC (prueba)";

    private final SupplierService suppliers;
    private final OrderService orders;

    public DemoDataLoader(SupplierService suppliers, OrderService orders) {
        this.suppliers = suppliers;
        this.orders = orders;
    }

    @Override
    public void run(ApplicationArguments args) {
        boolean createOrders = !suppliers.exists(SUPPLIER_ID);
        suppliers.seed(SUPPLIER_ID, "Proveedor Demo", NETWORK, ASSET, REGISTERED, SupplierStatus.VERIFIED);
        suppliers.seed(NEW_SUPPLIER_ID, "Proveedor Nuevo (por verificar)", NETWORK, ASSET, NEW_REGISTERED,
                SupplierStatus.PENDING_VERIFICATION);
        if (createOrders) {
            String supplier = SUPPLIER_ID.toString();
            orders.create(new CreateOrderRequest(supplier, AMOUNT, ALTERED), Organization.DEMO_ID);    // Orden A: destino alterado
            orders.create(new CreateOrderRequest(supplier, AMOUNT, REGISTERED), Organization.DEMO_ID); // Orden B: destino coincide
        }
    }
}
