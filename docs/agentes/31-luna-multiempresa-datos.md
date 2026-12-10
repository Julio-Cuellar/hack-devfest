# Luna 1: datos y aislamiento por organización

Rama `luna/mt-datos`. Lee `30-reglas-comunes-multiempresa.md` y las secciones «Decisiones» y «Reglas de aislamiento» de `docs/integracion/contrato-multiempresa.md`.

## Qué construyes
1. `organization_id` en `Supplier` y `PaymentOrder` (entidades hoy congeladas: **tienes permiso para añadir solo ese campo y su constructor/getter**). Obligatorio en el constructor. Los eventos y cambios de destino se acotan a través de su proveedor u orden.
2. Todo método de `SupplierRepository`, `PaymentOrderRepository`, `SupplierEventRepository`, `OrderEventRepository` y `SupplierDestinationChangeRepository` que lea o escriba datos de negocio recibe `organizationId` y filtra por él. No debe quedar ninguna consulta de negocio sin organización.
3. Los servicios (`SupplierService`, `OrderService`, `OrderReviewService`, `SupplierDestinationChangeService`, `StaleReviewRecovery`, `SupplierChangeOrderBlocker`) toman la organización de `CurrentTenant.get().organizationId()`. Las rutas internas sin petición usan el `organization_id` de la propia orden.
4. Un recurso de otra organización responde **404** con el mismo mensaje que un id inexistente.
5. Nombre de proveedor único **por organización** (hoy `existsByNameIgnoreCase` es global y revela existencia entre empresas).
6. Crear una orden con un proveedor de otra organización: 404 «Proveedor no encontrado.».
7. Permisos por función en los controladores con `CurrentTenant.require(Permission.X)` según la tabla del contrato. Las rutas exclusivas del dueño no cambian. Dueño siempre pasa. `advisor/` solo recibe `advisor.use`.
8. `tenancy/TenantBackfill` (`ApplicationRunner`, idempotente, desactivado en el perfil `test` igual que el cargador semilla): asegura la fila de la organización demo y pone `organization_id = DEMO_ID` en proveedores, órdenes y usuarios que lo tengan nulo.
9. `SupplierService.seed(...)` y los cargadores semilla usan la organización demo por defecto. **Las pruebas existentes deben seguir pasando** (los tokens demo son de la organización demo).

## Pruebas que escribes primero
- Dos organizaciones A y B con sesiones de `TenantFixtures`: B no ve proveedores ni órdenes de A en listados; leer, aprobar, rechazar, pedir revisión, pedir cambio de destino y ver eventos de un recurso de A estando en B dan 404; crear orden de B con proveedor de A da 404; el mismo nombre de proveedor puede existir en A y en B pero no dos veces en A.
- Permisos: contador sin `orders.create` recibe 403 al crear orden; con el permiso, 201; sin `suppliers.read` no lista; dueño siempre pasa; mensaje exacto «No tienes permiso para esta acción.».
- Una orden bloqueada de la organización A jamás invoca el gateway de Tangem (espía), también con el contexto de organización.
- `TenantBackfill`: asigna lo nulo a la organización demo, es idempotente y no toca lo que ya tiene organización.
- Las pruebas sin base de datos las puedes ejecutar tú; las de integración las corre el orquestador.

## Entregables
Código, pruebas, commits `test:`/`feat:`, y el informe de la regla 10.
