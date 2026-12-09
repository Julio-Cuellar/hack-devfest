# Plan individual: Luna-Plataforma (ChatGPT GPT-6 Luna, esfuerzo alto)

Rama `feat/backend-rest-platform`. Lee primero `docs/agentes/00-orquestacion.md`, `plan.md` y el contrato JSON en `docs/arquitectura-backend.html` (secciones «Contrato mínimo» y «Convenciones»).

## Tu alcance

Eres dueño de `mx.boveda.backend.security`, `mx.boveda.backend.suppliers` (controlador y DTO), `mx.boveda.backend.tangem` (implementaciones, configuración y controlador; **no** `TangemGateway` ni `IntegrationMode`, que están congelados) y `mx.boveda.backend.common.GlobalExceptionHandler`. **No** toques `mx.boveda.backend.orders`: lo implementa otro agente en paralelo.

## Entregables

### 1. Autenticación por token Bearer y roles (`security`)
- Filtro `OncePerRequestFilter` que lee `Authorization: Bearer <token>` y lo compara con `boveda.security.owner-token` y `boveda.security.accountant-token` (propiedades ya definidas en `application.yml`) con comparación de **tiempo constante** (`MessageDigest.isEqual`). Un token vacío o en blanco configurado **nunca** autentica, ni siquiera con `Bearer ` vacío.
- Si coincide, crea `Authentication` con la autoridad `Role.OWNER.authority()` o `Role.ACCOUNTANT.authority()`.
- **No debe borrar ni reemplazar una autenticación ya presente en el `SecurityContext`** cuando no hay cabecera: las pruebas del agente de órdenes usan `SecurityMockMvcRequestPostProcessors.user(...)`.
- `SecurityConfig` (te pertenece ya): rutas `/api/**` autenticadas; `OPTIONS` y preflight permitidos; sin sesión, sin CSRF, sin `httpBasic` ni formulario. Sin autenticación → `401` JSON `unauthorized` («Falta el token o no es válido.»), vía `AuthenticationEntryPoint`. Rol insuficiente → `403` JSON `forbidden` («Tu rol no puede ejecutar esta acción.»), vía `AccessDeniedHandler` **y** vía el handler global para `AccessDeniedException` lanzada por `@PreAuthorize`. Ambos con el formato `{ "error": { "code", "message" } }` (usa `GlobalExceptionHandler.body`).
- Los tokens jamás se escriben en logs ni en mensajes de error.
- CORS: orígenes permitidos desde `boveda.cors.origin` (lista separada por comas), métodos `GET, POST, OPTIONS`, cabeceras `Authorization, Content-Type`, sin credenciales de cookie.

### 2. `GET /api/me`
`{ "role": "owner"|"accountant", "permissions": { "createOrder", "rejectOrder", "requestReview" } }`. Contador: `createOrder=true`, resto `false`. Dueño: `rejectOrder=true`, `requestReview=true`, `createOrder=false`.

### 3. `GET /api/suppliers`
`{ "items": [ { "id", "name", "network", "asset", "registeredDestination" } ] }` ordenado por nombre. Cualquier rol autenticado. Usa `SupplierRepository`.

### 4. Gateways de Tangem y `GET /api/integration/tangem` (`tangem`)
Implementa `TangemGateway` (congelado) y elige el bean con `boveda.tangem.mode`:
- `unavailable` → `UnavailableTangemGateway`: `status()` = `NOT_CONNECTED`, `label` «Tangem pendiente de conexión»; `requestReview` devuelve `Failed("Tangem pendiente de conexión", REAL)` (no debería llamarse; el servicio de órdenes lo corta antes).
- `simulated` → `SimulatedTangemGateway`: `status()` = `SIMULATED`, `label` «Simulación». `requestReview`: si `boveda.tangem.operation` = `review_request` devuelve `Confirmed("sim-" + attemptId, SIMULATED)`; si = `read_only` devuelve `ReadOnly("Consulta de solo lectura aceptada. No se creó ninguna solicitud.", SIMULATED)`. Determinista, sin red, sin hilos ocultos. Registra cuántas veces se invocó (contador atómico accesible a pruebas, por ejemplo `invocations()`).
- `real` → no hay adaptador autorizado todavía: el contexto debe **fallar al arrancar con un mensaje claro** («Adaptador real de Tangem pendiente: confirmar operación, wallet y red con la mesa técnica») en lugar de simular. Un valor desconocido de `mode` también falla al arrancar.
- Valor por defecto del modo: `unavailable` (ya en `application.yml`).
- `GET /api/integration/tangem` devuelve `{ status, label, operation, network }` usando `gateway.status()`; `operation` y `network` salen de `boveda.tangem.operation` y `boveda.tangem.network`. Cualquier rol autenticado.

### 5. Errores globales (`GlobalExceptionHandler`, ampliar)
Conserva `handleApi`. Agrega, todos con el formato único: `MethodArgumentNotValidException` y `ConstraintViolationException` → `422 validation_failed` con `fields`; `HttpMessageNotReadableException` y tipos de argumento inválidos → `422 validation_failed` («El cuerpo de la petición no es válido.»); ruta inexistente (`NoResourceFoundException`, `NoHandlerFoundException`) → `404 not_found`; `AccessDeniedException` → `403 forbidden`; cualquier otra `Exception` → `500` con `code:"internal_error"` y mensaje genérico, **sin trazas ni detalles internos**, y la excepción registrada en el log sin datos sensibles.

## Pruebas obligatorias (TDD, una por línea, antes del código)

Usa `@IntegrationTest` (MockMvc + PostgreSQL embebido) con propiedades de prueba (`@TestPropertySource`) que fijen tokens **sintéticos** y el modo de Tangem. Para ejercitar roles sin depender de `orders`, define en las pruebas un controlador de prueba pequeño (`@TestConfiguration`/`@RestController` dentro de `src/test`) con `@PreAuthorize`.

| # | Prueba | Debe garantizar |
|---|---|---|
| 1 | sin token | `401` y cuerpo `{"error":{"code":"unauthorized",...}}` |
| 2 | token inválido y token vacío | `401`; con tokens configurados vacíos, `Authorization: Bearer ` y `Bearer` nunca autentican |
| 3 | token owner/accountant | `GET /api/me` devuelve rol y permisos exactos para cada uno |
| 4 | rol insuficiente | `403 forbidden` con el formato único (ruta de prueba con `@PreAuthorize`) |
| 5 | contexto previo | una petición con `user(...)` de `spring-security-test` y sin cabecera sigue autenticada (el filtro no limpia) |
| 6 | comparación constante | la comparación pasa por un método con `MessageDigest.isEqual` (prueba unitaria del comparador) y no hay token en logs (captura de logs en la prueba de 401) |
| 7 | proveedores | `GET /api/suppliers` ordenado, con los cinco campos, y `401` sin token |
| 8 | tangem unavailable | `/api/integration/tangem` → `not_connected` y la etiqueta exacta |
| 9 | tangem simulated | → `simulated` + `Simulación`; `requestReview` con `review_request` → `Confirmed(sim-…)`; con `read_only` → `ReadOnly`; contador de invocaciones |
| 10 | tangem real/desconocido | el contexto no arranca y el mensaje es claro (`ApplicationContextRunner`) |
| 11 | CORS | preflight `OPTIONS` desde `boveda.cors.origin` responde con las cabeceras esperadas; un origen no listado no recibe `Access-Control-Allow-Origin` |
| 12 | errores globales | validación → `422 fields`; JSON roto → `422`; ruta inexistente → `404 not_found`; excepción inesperada → `500 internal_error` sin filtrar el mensaje original |

## Hecho cuando

`./mvnw -q -B verify` desde `backend/` está en verde, cobertura de líneas de `security`, `tangem`, `suppliers` y `common` ≥ 80 %, commits RED y GREEN en tu rama, y tu informe final con la evidencia real. Indica en el informe cualquier propiedad nueva de configuración que necesites en `application.yml` (congelado) como propuesta de diff.
