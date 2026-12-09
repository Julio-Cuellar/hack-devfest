# LU2 — Cambio de cuenta del proveedor

Lee primero `docs/agentes/10-reglas-comunes-ola.md` y la sección 1 (reglas de `destination-changes`) de `docs/integracion/contrato-proveedores-asesor.md`. Trabajas en tu worktree y tu rama; no hagas push ni merge.

## Alcance
Eres dueño de: el paquete nuevo `mx.boveda.backend.suppliers.changes` (controlador, servicio, DTOs de petición), `suppliers/SupplierDestinationChangeRepository` (puedes añadir consultas), `orders/SupplierChangeOrderBlocker` (clase nueva) y las pruebas nuevas de cambio de cuenta.
Puedes **añadir** consultas a `orders/PaymentOrderRepository` si las necesitas, sin cambiar las existentes.
Ya existen y **no los editas**: `Supplier` (con `setStatus` y `setRegisteredDestination`), `SupplierDestinationChange`, `SupplierEvent`, enums, `SupplierResponses` y `SupplierViews` (úsalos para armar `SupplierDetailResponse` y `ChangeDecisionResponse`).
No toques `SuppliersController` ni `SupplierService`: son de LU1, que trabaja en paralelo con alta y verificación. En tus pruebas crea los proveedores con el constructor de 5 argumentos (quedan `verified`).

## Entregables
1. `POST /api/suppliers/{id}/destination-changes` (solo contador). `404` si el proveedor no existe; `409 invalid_state` si no está `verified` o ya hay una solicitud `pending` (mensajes del contrato); `422` con `fields` para `newDestination` (formato EVM con `OrderRules.EVM_ADDRESS`, distinta de la registrada sin distinguir mayúsculas) y `reason` (obligatorio, máx. 255). Crea la solicitud (`SupplierDestinationChange`) y el evento `destination_change_requested` con motivo y `changeId`, en una transacción. Responde `201` con `SupplierDetailResponse`. Dos solicitudes simultáneas: solo una `201` (apóyate en una consulta atómica o un bloqueo; documenta cuál y prueba con 8 hilos).
2. `POST …/destination-changes/{changeId}/approve` y `…/reject` (solo dueño). Transición con `UPDATE SupplierDestinationChange c SET status = …, decisionReason = …, decidedAt = :now WHERE c.id = :cid AND c.supplier.id = :sid AND c.status = PENDING` (consulta `@Modifying` en el repositorio, devuelve el número de filas). 0 filas: `404 not_found` si la solicitud no existe o no pertenece al proveedor, `409 invalid_state` («La solicitud ya fue resuelta.») si ya estaba resuelta. `reject` exige `reason` no vacío (máx. 255) y lo guarda como `decisionReason`; `approve` no lleva cuerpo.
3. Al **aprobar**, en la misma transacción: actualiza `suppliers.registered_destination` a `newDestination`; escribe el evento `destination_change_approved`; y bloquea las órdenes del proveedor en estado `pending` cuyo `requestedDestination` no coincide (sin distinguir mayúsculas) con el nuevo destino. Eso lo hace `SupplierChangeOrderBlocker.blockPendingOrders(Supplier, String newDestination)`, que devuelve cuántas bloqueó: para cada una `status = blocked`, `reason` = «La cuenta registrada del proveedor cambió; crea la orden de nuevo con la cuenta nueva.», `updatedAt` actualizado, y un `OrderEvent` de tipo `order_blocked` con ese motivo. El cambio de estado debe ser un `UPDATE … WHERE id = :id AND status = 'pending'` por orden, para no pisar a una revisión que la haya reclamado a la vez; cuenta solo las que realmente cambiaron. No toques órdenes en otros estados. `blockedOrders` en la respuesta es ese número.
4. Al **rechazar**: solicitud `rejected`, evento `destination_change_rejected` con el motivo; el destino no cambia; `blockedOrders = 0`.
5. Respuestas `200 ChangeDecisionResponse` (usa `SupplierViews.detail`).

## Pruebas obligatorias (primero RED)
`@IntegrationTest`, limpieza en `@BeforeEach` y `@AfterEach` (regla 7; añade las tablas de órdenes en el orden correcto). Usa `SecurityMockMvcRequestPostProcessors.user(...)` con rol OWNER/ACCOUNTANT como las demás pruebas, y `@MockitoBean TangemGateway` donde cruces con revisión.
- Solicitud: `201` y evento; dueño `403`; sin token `401`; proveedor inexistente `404`; proveedor `pending_verification` o `rejected` `409`; segunda solicitud con una `pending` `409`; destino igual (otras mayúsculas) `422`; destino mal formado `422`; motivo vacío `422`; ocho solicitudes simultáneas: una `201`.
- Aprobar: destino actualizado; solicitud `approved`; con tres órdenes `pending` (una con el destino nuevo, dos con el viejo) se bloquean solo las dos del viejo, cada una con evento `order_blocked`, `blockedOrders = 2`; las órdenes `blocked`, `review_requested`, `review_in_progress` y `rejected` quedan igual; contador `403`; segunda aprobación `409`; `changeId` de otro proveedor `404`; ocho aprobaciones simultáneas: una `200`, siete `409`, una sola vez bloqueadas las órdenes.
- Rechazar: destino intacto, motivo guardado, órdenes intactas; sin motivo `422`.
- Cruce con órdenes: tras aprobar, `POST /api/orders` con el destino nuevo → `pending`; con el viejo → `blocked`. Una orden que estaba `pending` con el destino viejo y se bloqueó no puede revisarse (`409`) y el `TangemGateway` recibe cero llamadas (`never()`).
- Reclamo concurrente: si una revisión reclamó la orden (`review_in_progress`) antes de aprobar, el bloqueo no la toca.

## Validación
`cd backend && ./mvnw -q -B -o test` en verde (incluidas las pruebas ajenas) y cobertura de líneas ≥ 80 % del paquete `suppliers.changes` y de `SupplierChangeOrderBlocker`.
