# LU1 — Proveedores: alta, verificación, detalle y regla en órdenes

Lee primero `docs/agentes/10-reglas-comunes-ola.md` y la sección 1 de `docs/integracion/contrato-proveedores-asesor.md`. Trabajas en tu worktree y tu rama; no hagas push ni merge.

## Alcance
Eres dueño de: `suppliers/SuppliersController` (amplíalo), `suppliers/SupplierService` (nuevo), `suppliers/SupplierRepository` (puedes añadir consultas), DTOs de petición de proveedor (nuevos), `orders/OrderService` (**solo** la regla de proveedor verificado), `demo/DemoDataLoader` y `DemoDataLoaderTest`, y las pruebas `suppliers/*`.
Ya existen y **no los editas**: entidades y enums congelados, `SupplierResponses` y `SupplierViews` (ya arman `SupplierResponse`, `SupplierDetailResponse` y sus partes; úsalos), y el repositorio `SupplierDestinationChangeRepository` (lo mantiene LU2; tú solo lo lees vía `SupplierViews`).
No toques `suppliers/changes/**` ni `orders/SupplierChangeOrderBlocker`: son de LU2.

## Entregables
1. `GET /api/suppliers`: devuelve `{ items: [SupplierResponse] }` (con `status`, `createdAt`, `pendingChange`), ordenado por nombre, cualquier rol. Mantén compatibles `id`, `name`, `network`, `asset`, `registeredDestination`.
2. `GET /api/suppliers/{id}`: `SupplierDetailResponse`; `404 not_found` («Proveedor no encontrado.») si no existe.
3. `POST /api/suppliers` (solo contador): validaciones y mensajes **exactos** del contrato; `201` con el detalle, estado `pending_verification` y evento `supplier_created`. Nombre único sin distinguir mayúsculas (compara con `lower(name)` también bajo concurrencia: prueba que dos altas simultáneas con el mismo nombre dejan una sola fila y la otra recibe `422`; usa una restricción única sobre `lower(name)` solo si puedes crearla con `ddl-auto: update`; si no, serializa con un bloqueo de aplicación y explícalo en el informe). Recorta espacios al inicio y al final del nombre.
4. `POST /api/suppliers/{id}/verify` y `POST /api/suppliers/{id}/reject` (solo dueño): transición atómica con `UPDATE … WHERE id = :id AND status = 'pending_verification'` (consulta `@Modifying` en el repositorio); 0 filas → `409 invalid_state`, o `404` si el proveedor no existe. Escribe el evento `supplier_verified` o `supplier_rejected` (con el motivo) en la misma transacción. `reject` exige `reason` no vacío (máx. 255).
5. **Regla en órdenes:** `OrderService.create` rechaza con `422 validation_failed` y el campo `supplierId` («El proveedor no está verificado.») cuando el proveedor existe pero su estado no es `verified`. No cambies nada más de esa clase.
6. **Semilla:** `DemoDataLoader` mantiene `Proveedor Demo` como verificado y añade `Proveedor Nuevo (por verificar)` según el contrato (id, destino, estado). Sigue idempotente y crea los eventos `supplier_created` (y `supplier_verified` para el demo) con el mismo servicio que la API. Actualiza `DemoDataLoaderTest`: dos proveedores, órdenes A y B intactas, segunda ejecución sin duplicados.

## Pruebas obligatorias (primero RED)
Una clase por tema, con `@IntegrationTest` y limpieza en `@BeforeEach` y `@AfterEach` (regla 7):
- Alta: contador `201` con evento; dueño `403`; sin token `401`; nombre duplicado (mayúsculas distintas) `422 name`; dirección inválida `422 registeredDestination`; nombre vacío y de 1 carácter y de 121; `network` y `asset` vacíos; `fields` lista todos los errores a la vez.
- Verificación: dueño verifica `200`; contador `403`; segunda verificación `409`; rechazo con y sin motivo; `404` con id inexistente y con id mal formado (`422` o `404` según `GlobalExceptionHandler`; sigue lo que ya hace); dos verificaciones concurrentes (8 hilos): una `200`, el resto `409`.
- Detalle y lista: eventos en orden cronológico; `pendingChange` es `null` sin solicitud y trae la solicitud cuando insertas una fila `pending` por repositorio; la lista conserva el orden por nombre.
- Órdenes: proveedor `pending_verification` y `rejected` → `422 supplierId`; `verified` → comportamiento actual intacto (A bloqueada, B pendiente). Las pruebas existentes de órdenes deben seguir en verde sin cambios.
- Semilla: ver entregable 6.

## Validación
`cd backend && ./mvnw -q -B -o test` (todo en verde, incluidas las pruebas existentes) y cobertura de líneas ≥ 80 % del paquete `suppliers` (informe `target/site/jacoco` tras `./mvnw -q -B -o verify` si puedes).
