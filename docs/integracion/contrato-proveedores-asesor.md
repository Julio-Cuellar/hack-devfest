# Contrato: proveedores, cambio de cuenta y asesor de créditos

Fuente de verdad de esta ola. Extiende `plan.md` y `docs/arquitectura-backend.html`; no cambia lo ya publicado salvo lo marcado como **cambio**.
Convenciones heredadas: base `/api`, JSON camelCase, `Authorization: Bearer <token>`, importes como texto decimal, fechas ISO-8601 UTC con `Z`, valores de enum en minúsculas con guion bajo. Errores con un solo formato: `{ "error": { "code", "message", "fields?" }, "order?" }`, donde `fields` es una **lista** `[{ "field", "message" }]`.

## 1. Proveedores

### Tipos
```jsonc
Supplier = {
  "id": "uuid", "name": "Proveedor Demo", "network": "EVM · red de prueba (por confirmar)", "asset": "USDC (prueba)",
  "registeredDestination": "0x…", "status": "pending_verification | verified | rejected",
  "createdAt": "2026-12-09T22:40:40.360478Z",
  "pendingChange": Change | null          // solo en las listas y el detalle; null si no hay solicitud pendiente
}
SupplierEvent = { "id", "type", "reason": string|null, "changeId": uuid|null, "createdAt" }
  // type: supplier_created | supplier_verified | supplier_rejected |
  //       destination_change_requested | destination_change_approved | destination_change_rejected
Change = {
  "id", "previousDestination", "newDestination", "reason", "status": "pending | approved | rejected",
  "decisionReason": string|null, "createdAt", "decidedAt": string|null
}
SupplierDetail = Supplier + { "events": [SupplierEvent]  /* más reciente al final */, "destinationChanges": [Change] /* más reciente primero */ }
```

### Rutas
| Ruta | Rol | Cuerpo | Resultado |
|---|---|---|---|
| `GET /api/suppliers` (**cambio**: añade `status`, `createdAt`, `pendingChange`) | ambos | — | `{ "items": [Supplier] }` ordenado por nombre |
| `GET /api/suppliers/{id}` | ambos | — | `SupplierDetail`; `404 not_found` |
| `POST /api/suppliers` | contador | `{ name, network, asset, registeredDestination }` | `201 SupplierDetail` en `pending_verification` con el evento `supplier_created`; `422 validation_failed` con `fields` |
| `POST /api/suppliers/{id}/verify` | dueño | — | `200 SupplierDetail` en `verified`, evento `supplier_verified`; `409 invalid_state` si no estaba en `pending_verification` |
| `POST /api/suppliers/{id}/reject` | dueño | `{ reason }` | `200 SupplierDetail` en `rejected`, evento con el motivo; `409` si no estaba en `pending_verification`; `422` si falta el motivo |
| `POST /api/suppliers/{id}/destination-changes` | contador | `{ newDestination, reason }` | `201 SupplierDetail` con `pendingChange`; evento `destination_change_requested` |
| `POST /api/suppliers/{id}/destination-changes/{changeId}/approve` | dueño | — | `200 { "supplier": SupplierDetail, "blockedOrders": n }` |
| `POST /api/suppliers/{id}/destination-changes/{changeId}/reject` | dueño | `{ reason }` | `200 { "supplier": SupplierDetail, "blockedOrders": 0 }` |

Validaciones de `POST /api/suppliers`: `name` 2–120 caracteres sin espacios sobrantes y **único sin distinguir mayúsculas** (`fields: name`, «Ya existe un proveedor con ese nombre.»); `network` y `asset` obligatorios, máx. 255; `registeredDestination` debe cumplir `OrderRules.EVM_ADDRESS` (`fields: registeredDestination`, «El destino debe ser una dirección EVM válida (0x y 40 caracteres hexadecimales).»). Autorización antes que validación: el dueño recibe `403` aunque el cuerpo sea inválido.

Reglas de `destination-changes`:
- Solo el proveedor `verified` puede pedir cambio; si no, `409 invalid_state` («Solo se puede cambiar la cuenta de un proveedor verificado.»).
- Una sola solicitud `pending` por proveedor; otra da `409 invalid_state` («Ya hay un cambio de cuenta pendiente.»).
- `newDestination` con formato EVM válido y distinta de la registrada sin distinguir mayúsculas (`fields: newDestination`, «La cuenta nueva es igual a la registrada.»); `reason` obligatorio, máx. 255.
- Aprobar o rechazar usa `UPDATE … WHERE id = :cid AND status = 'pending'`; si afecta 0 filas, `409 invalid_state` («La solicitud ya fue resuelta.»). Dos aprobaciones simultáneas: una `200` y el resto `409`. Un `changeId` que no pertenece al proveedor da `404 not_found`.
- **Aprobar**, en la misma transacción: la solicitud pasa a `approved`, `suppliers.registered_destination` toma `newDestination`, se escribe `destination_change_approved`, y **cada orden `pending` de ese proveedor cuyo `requestedDestination` no coincide (sin distinguir mayúsculas) con el nuevo destino pasa a `blocked`**, con `reason` «La cuenta registrada del proveedor cambió; crea la orden de nuevo con la cuenta nueva.» y un evento `order_blocked` con el mismo motivo. `blockedOrders` es ese número. Las órdenes en `review_in_progress`, `review_requested`, `review_unconfirmed` o `rejected` no se tocan.
- **Rechazar**: la solicitud pasa a `rejected` con `decisionReason`, evento `destination_change_rejected`; el destino no cambia.

### Cambio en órdenes
`POST /api/orders` con un proveedor que no está `verified` responde `422 validation_failed` con `fields: [{ "field": "supplierId", "message": "El proveedor no está verificado." }]`.

### Semilla
`Proveedor Demo` (id `33333333-3333-4333-8333-333333333301`) queda `verified`. Se añade `Proveedor Nuevo (por verificar)` (id `33333333-3333-4333-8333-333333333302`, destino `0xfB6916095ca1df60bB79Ce92cE3Ea74c37c5d359`, mismos `network` y `asset`) en `pending_verification`, para probar la verificación sin crear nada. La semilla sigue siendo idempotente.

## 2. Asesor de créditos (Cuentas Claras)

Flujo: app → `POST /api/advisor/messages` (Spring) → `POST http://127.0.0.1:8091/advise` (servicio Node de `advisor/`).
Privacidad (heredada de Cuentas Claras, P1–P5): **nada se guarda**. Ni imágenes, ni textos, ni respuestas, ni identificadores; ningún log ni mensaje de error incluye el cuerpo. El único registro permitido es una línea anónima del servicio Node con `fecha`, `tipo_entrada`, `semaforo` y `estado_sipres`.

### `GET /api/advisor/status` (ambos roles)
`{ "status": "connected | not_connected", "llm": true|false, "label": "Asesor conectado" | "Asesor sin modelo de IA: solo formulario guiado" | "Asesor pendiente de conexión" }`. Siempre `200`; si el servicio Node no responde, `status: not_connected`, `llm: false`.

### `POST /api/advisor/messages` (ambos roles)
```jsonc
{
  "messages": [ { "text": "Me ofrecen $3,000 y solo depositan $2,100…" } ],   // 0–10 elementos, text ≤ 2000 caracteres
  "image": { "mediaType": "image/jpeg | image/png | image/webp", "dataBase64": "…" },  // opcional; ≤ 4 MiB decodificada
  "form": FormTienda | FormPrestamo | FormCobranza                       // opcional; si viene, NO se usa el modelo de IA
}
```
Debe venir al menos una de `messages` (con texto), `image` o `form`; si no, `422`.
```jsonc
FormTienda   = { "kind": "tienda", "product": string?, "cashPrice": "7999.00", "downPayment": "0"?, "payment": "149.00",
                 "periodicity": "semanal | quincenal | mensual | diario", "numberOfPayments": 104,
                 "initialFee": "0"?, "periodicFee": "0"? }
FormPrestamo = { "kind": "prestamo", "lenderName": string, "legalName": string?, "offeredAmount": "3000.00",
                 "depositedAmount": "2100.00", "totalToPay": "3600.00", "termDays": 7,
                 "asksAdvance": false, "asksContacts": false, "asksPhotos": false, "pressure": false }
FormCobranza = { "kind": "cobranza" }
```
Respuesta `200`:
```jsonc
{ "action": "answer | clarify",            // clarify = faltan datos; text trae la pregunta
  "text": "🔴 En abonos, esta TV te cuesta $15,496. De contado cuesta $7,999. …",
  "semaphore": "red | yellow | green | gray | null",
  "kind": "tienda | prestamo | cobranza | unknown",
  "warnings": ["cetes_respaldo:…"] }       // códigos técnicos; la app puede ignorarlos o mostrarlos pequeños
```
Errores: `422 validation_failed` (sin entrada, texto o imagen demasiado grandes, `form` inválido, con `fields`); `503 advisor_not_connected` («Asesor pendiente de conexión») si el modo es `unavailable` o el servicio Node no responde a tiempo.

Sin `ANTHROPIC_API_KEY` el servicio Node solo atiende `form`; con `messages` o `image` responde `200` con `action: "clarify"`, `semaphore: null`, `kind: "unknown"`, `warnings: ["llm_not_configured"]` y un texto que invita a usar el formulario guiado.

### Servicio Node (`advisor/`)
- `GET /health` → `{ "ok": true, "llm": true|false }`.
- `POST /advise`: mismo cuerpo y misma respuesta que la API de Spring (el color interno `rojo|amarillo|verde|gris` se traduce a `red|yellow|green|gray`). Entrada inválida: `400 { "error": { "code": "validation_failed", "message", "fields?" } }`.
- Variables: `PORT` (8091), `ANTHROPIC_API_KEY` (opcional), `ADVISOR_MODEL` (por defecto `claude-haiku-5-5`), `BANXICO_TOKEN` (opcional; sin él se usa el respaldo del propio módulo y se marca en `warnings`). Escucha solo en `127.0.0.1`.

## 3. API de datos de Flutter (firmas congeladas)

`mobile/lib/models.dart` y `mobile/lib/api_client.dart` añaden, sin renombrar nada de lo existente:
```dart
class DestinationChange { id, previousDestination, newDestination, reason, status /* pending|approved|rejected */,
                          decisionReason?, DateTime createdAt, DateTime? decidedAt }
class SupplierEvent { id, type, reason?, changeId?, DateTime createdAt }
// Supplier gana: String status, DateTime? createdAt, DestinationChange? pendingChange, bool get isVerified
class SupplierDetail { Supplier supplier; List<SupplierEvent> events; List<DestinationChange> destinationChanges }
class ChangeDecision { SupplierDetail supplier; int blockedOrders }
class AdvisorStatus { String status; bool llm; String label; bool get connected }
class AdvisorImage { String mediaType; String dataBase64 }
class AdvisorForm { final Map<String, dynamic> json;
  AdvisorForm.store({product, required cashPrice, downPayment, required payment, required periodicity,
                     required numberOfPayments, initialFee, periodicFee});
  AdvisorForm.loan({required lenderName, legalName, required offeredAmount, required depositedAmount,
                    required totalToPay, required termDays, asksAdvance = false, asksContacts = false,
                    asksPhotos = false, pressure = false});
  AdvisorForm.collection(); }
class AdvisorReply { String action; String text; String? semaphore; String kind; List<String> warnings; bool get needsClarification }

// ApiClient
Future<SupplierDetail> supplier(String id);
Future<SupplierDetail> createSupplier({required String name, required String network, required String asset, required String registeredDestination});
Future<SupplierDetail> verifySupplier(String id);
Future<SupplierDetail> rejectSupplier(String id, String reason);
Future<SupplierDetail> requestDestinationChange(String id, {required String newDestination, required String reason});
Future<ChangeDecision> approveDestinationChange(String id, String changeId);
Future<ChangeDecision> rejectDestinationChange(String id, String changeId, String reason);
Future<AdvisorStatus> advisorStatus();
Future<AdvisorReply> advise({List<String> messages = const [], AdvisorImage? image, AdvisorForm? form});  // tiempo máximo 45 s
```
Pantallas y widgets con nombre fijo (para que los agentes se enlacen sin esperar):
`SettingsScreen()` · `SuppliersScreen({required ApiClient api, required Session session})` · `SupplierDetailScreen({required ApiClient api, required Session session, required String supplierId})` · `NewSupplierScreen({required ApiClient api})` · `AdvisorScreen({required ApiClient api, required Session session})` · `DestinationDiff({required String expected, required String actual, ...})` en `lib/widgets/destination_diff.dart`.
