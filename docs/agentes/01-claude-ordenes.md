# Plan individual: Claude-Órdenes

Rama `feat/backend-rest-orders`. Lee primero `docs/agentes/00-orquestacion.md`, `plan.md` y el contrato JSON en `docs/arquitectura-backend.html` (secciones «Contrato mínimo», «Estados» y «Secuencias»).

## Tu alcance (eres dueño de `mx.boveda.backend.orders` salvo los archivos congelados)

Dominio de órdenes completo: captura, lectura, rechazo, solicitud de revisión con un solo intento activo, historial y recuperación de arranque. **No** implementes autenticación por token, CORS, `/api/me`, `/api/suppliers`, `/api/integration/tangem` ni ninguna implementación de `TangemGateway`: eso es de Luna-Plataforma.

Clases a crear (nombres sugeridos): `OrderController`, `OrderService`, `OrderReviewService`, `StaleReviewRecovery`, DTOs (`OrderResponse`, `CreateOrderRequest`, `RejectOrderRequest`, `ReviewResponse`, `EventResponse`) y métodos de consulta/actualización condicional en `PaymentOrderRepository` y `OrderEventRepository` (esos dos archivos sí puedes ampliarlos).

## Contrato (resumen; el detalle está en el HTML)

| Ruta | Rol | Resultado |
|---|---|---|
| `POST /api/orders` | `ACCOUNTANT` | cuerpo `{supplierId, amount (texto decimal), requestedDestination}`. `201` con la orden `pending` o `blocked`. `422` con `fields`. `404` si el proveedor no existe |
| `GET /api/orders` | cualquier rol autenticado | `{items:[...]}` más reciente primero, sin `events` |
| `GET /api/orders/{id}` | cualquier rol autenticado | orden con `events` en orden cronológico; `404` |
| `POST /api/orders/{id}/reject` | `OWNER` | cuerpo `{reason}`; `200` con la orden y `events`; solo desde `pending` |
| `POST /api/orders/{id}/review` | `OWNER` | sin cuerpo; `200 {order, outcome, result?, integration:{mode,label}}` |

Roles con `@PreAuthorize("hasRole('OWNER')")` / `hasRole('ACCOUNTANT')` (ya hay seguridad por métodos habilitada). Errores solo con `ApiException` (fábricas ya definidas).

Orden JSON: `id, supplier{id,name}, amount (string), network, asset, requestedDestination, registeredDestinationSnapshot, status, reason, reviewAttemptId, createdAt, updatedAt, events?`. Evento: `id, type, reason, integrationReference, integrationMode, createdAt` (valores en minúsculas con guion bajo; los enums ya serializan así con `@JsonValue`). Fechas ISO-8601 UTC. `amount` se serializa como texto decimal sin notación científica, sin ceros de relleno por encima de 2 decimales (`"1500.00"`).

## Reglas de negocio (decisiones ya tomadas)

1. **Captura.** Valida: `supplierId` existente (si no, `404 not_found`); `amount` texto decimal > 0, con escala ≤ 6 (USDC; constante configurable en una clase tuya) y sin notación científica; `requestedDestination` con formato `0x` + 40 hexadecimales. Error → `422 validation_failed` con `fields:[{field,message}]` (todos los campos inválidos a la vez). Red, activo y copia del destino registrado se toman del proveedor (`PaymentOrder` ya lo hace en su constructor); el cliente nunca los envía.
2. **Orden A (destino alterado).** Si `requestedDestination` ≠ destino registrado (comparación sin distinguir mayúsculas), se guarda `blocked` con `reason = "El destino solicitado no coincide con el destino registrado del proveedor."`, eventos `order_created` y `order_blocked` (con el motivo), todo en **una** transacción, y responde `201` con la orden. Si coincide: `pending` con evento `order_created`.
3. **Revisión (`POST …/review`), este orden exacto:**
   1. Cargar la orden (`404`). Si está `blocked` → `409 invalid_state` con la `order` actual y el motivo, **sin llamar al gateway**. Si está `review_in_progress` → `409` «Ya hay una solicitud en curso para esta orden.». Cualquier otro estado distinto de `pending` → `409`.
   2. Revalidar: `requestedDestination` vs `registeredDestinationSnapshot`. Si difiere → `UPDATE … SET status='blocked', reason=… WHERE id=:id AND status='pending'` + evento `order_blocked` (misma transacción) y `409` con la orden bloqueada. **Cero llamadas al gateway.**
   3. `gateway.status()`: si `NOT_CONNECTED` → guardar evento `review_unavailable` («Tangem pendiente de conexión», la orden sigue `pending`; el evento debe quedar confirmado aunque después lances la excepción) y lanzar `ApiException.tangemNotConnected(ordenDto)`.
   4. **TX1** (reclamo atómico, método `@Modifying` en el repositorio): `UPDATE payment_orders SET status='review_in_progress', review_attempt_id=:attempt, updated_at=:now WHERE id=:id AND status='pending'`. Si afecta 0 filas → recargar la orden (si no existe, `404`) y `409` «Ya hay una solicitud en curso…» con la orden actual. Si afecta 1 fila → insertar evento `review_started` en la misma transacción.
   5. Llamar `gateway.requestReview(new ReviewRequest(...))` con los datos **persistidos** de la orden (`requestedDestination`), **fuera de cualquier transacción**. Si lanza una excepción inesperada, trátala como `Uncertain`.
   6. **TX2** según resultado, siempre con `WHERE id=:id AND review_attempt_id=:attempt AND status='review_in_progress'` y evento en la misma transacción:
      - `Confirmed` → `review_requested` + evento `review_requested` (`integrationReference`, `integrationMode`); `outcome:"confirmed"`.
      - `ReadOnly` → vuelve a `pending` + evento `review_read_only` (`reason`=detail, `integrationMode`); `outcome:"read_only"`, `result` con el detalle.
      - `Failed` → vuelve a `pending` + evento `review_failed`; `outcome:"failed"`, `result`.
      - `Uncertain` → `review_unconfirmed` + evento `review_unconfirmed`; `outcome:"uncertain"`, `result`.
   7. Respuesta `200 {order (con events), outcome, result?, integration:{mode: result.mode().value(), label: result.mode().label()}}`.
   `TransactionTemplate` o beans separados: cuidado con la autoinvocación de `@Transactional`.
4. **Rechazo.** `reason` no vacío (si no, `422` con `fields:[{field:"reason",...}]`). `UPDATE … SET status='rejected', reason=:r, updated_at=:now WHERE id=:id AND status='pending'`; 1 fila → evento `order_rejected` y `200`; 0 filas → `404` si no existe, `409` con la orden actual si existe (incluye `blocked`).
5. **Recuperación al arrancar** (`ApplicationRunner` o método público invocable por la prueba): las órdenes `review_in_progress` con `updated_at` anterior a `boveda.tangem.stale-after` (60 s) pasan a `review_unconfirmed` con evento `review_unconfirmed`. Tiene que ser testeable sin esperar 60 s (recibe `Duration` o `Clock`).
6. **Historial** ordenado por `createdAt` ascendente y desempate estable.

## Pruebas obligatorias (TDD, escribe cada una antes del código)

Usa `@IntegrationTest` y `@MockitoBean TangemGateway`. Para autenticar en MockMvc usa `SecurityMockMvcRequestPostProcessors.user("x").roles("OWNER")` o `"ACCOUNTANT"`. Limpia `order_events`, `payment_orders` y `suppliers` en `@BeforeEach`.

| # | Prueba | Debe garantizar |
|---|---|---|
| 1 | captura B | `201`, `status=pending`, `events=[order_created]`, red y activo del proveedor |
| 2 | captura A | `201`, `status=blocked`, `reason` exacto, eventos `order_created` y `order_blocked`, `registeredDestinationSnapshot` ≠ `requestedDestination` |
| 3 | A: `review` | `409 invalid_state`, orden `blocked`, `verifyNoInteractions(gateway)` |
| 4 | validación | `422` con `fields` para importe 0, negativo, con 7 decimales, texto, destino inválido |
| 5 | permisos | `ACCOUNTANT` en `review`/`reject` → `403`; `OWNER` en `POST /api/orders` → `403` |
| 6 | B confirmado | `200`, `outcome=confirmed`, estado `review_requested`, eventos `review_started` y `review_requested` con referencia y modo, `integration.label` |
| 7 | simulación | resultado con `IntegrationMode.SIMULATED` → `integration.mode="simulated"` y `label="Simulación"` |
| 8 | solo lectura | `ReadOnly` → orden sigue `pending`, `outcome=read_only`, evento `review_read_only`, **no** `review_requested` |
| 9 | fallo e incierto | `Failed` → `pending` + `review_failed`; `Uncertain` → `review_unconfirmed`; excepción del gateway → `review_unconfirmed` |
| 10 | sin conexión | `status()=NOT_CONNECTED` → `503 tangem_not_connected`, orden `pending`, evento `review_unavailable` persistido, `requestReview` nunca invocado |
| 11 | **concurrencia** | 8 hilos con `CyclicBarrier` sobre la misma orden `pending`; el gateway se bloquea ~300 ms con un `CountDownLatch`; resultado: exactamente un `200` y siete `409`, `verify(gateway, times(1)).requestReview(any())`, un solo evento `review_started` |
| 12 | reload | tras la revisión, `GET /api/orders/{id}` desde otra transacción devuelve el mismo estado y todos los eventos en orden |
| 13 | rechazo | desde `pending` → `200 rejected` + `order_rejected`; desde `blocked`, `review_requested` y `review_in_progress` → `409`; motivo vacío → `422`; id inexistente → `404` |
| 14 | recuperación | una orden `review_in_progress` vieja pasa a `review_unconfirmed` con evento; una reciente no cambia |
| 15 | lista | `GET /api/orders` ordena más reciente primero y no incluye `events` |
| 16 | revalidación | si el snapshot ya no coincide con el destino solicitado al revisar (forzado con SQL en la prueba) → `409`, `blocked`, evento `order_blocked`, cero llamadas |

## Hecho cuando

`./mvnw -q -B verify` desde `backend/` está en verde, cobertura de líneas del paquete `orders` ≥ 80 %, commits RED y GREEN en tu rama, y tu informe final con la evidencia real.
