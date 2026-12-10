# Contrato multiempresa, equipo y JWT (fase 0)

Estado: **propuesta para aprobación del equipo** (AGENTS.md: cambia esquema de datos y seguridad). Rama `feat/multiempresa`, apilada sobre `feat/login-registro` (PR #8). Fuente de verdad de los cuatro frentes de implementación.

## Decisiones

| # | Decisión |
|---|---|
| M1 | Cada dueño tiene su **organización**. Registrar un dueño la crea. Todo dato de negocio (proveedores, órdenes, y por herencia eventos y cambios) pertenece a una organización. |
| M2 | Un **contador pertenece a la organización de un dueño** y solo entra por **invitación de un solo uso**. El registro libre de contador desaparece; el registro sin código crea un dueño. |
| M3 | Permisos **por función** concedidos por el dueño a cada contador (`Permission`). Las acciones exclusivas del dueño (verificar, rechazar, aprobar, pedir revisión, equipo) las rige el **rol**, no un permiso. El dueño tiene todos los permisos. |
| M4 | La organización **solo** sale del contexto autenticado (`CurrentTenant.get()`), nunca del cuerpo ni de la URL. Un recurso de otra organización responde **404** (mismo mensaje que un id inexistente), nunca 403. |
| M5 | **El JWT anuncia, la base decide.** El JWT lleva rol, organización y permisos para que la app sepa qué mostrar. El servidor, en cada petición, vuelve a leer usuario, organización y permisos de la base. Un cambio de permisos o una revocación aplican al instante. |
| M6 | JWT **HS256 sin dependencia nueva** (`javax.crypto` + Jackson). La clave viene de `AUTH_JWT_SECRET` (mínimo 32 bytes); sin ella el servidor no arranca. |
| M7 | Los tokens demo siguen funcionando y pertenecen a la **organización demo** (`Organization.DEMO_ID`, `00000000-0000-0000-0000-00000000d3a0`). Los datos y usuarios anteriores se asignan a ella con un relleno idempotente al arrancar. |

## Congelado en la fase 0 (no cambiar sin avisar al orquestador)

| Pieza | Ubicación |
|---|---|
| `Permission` (`suppliers.read`, `suppliers.create`, `orders.read`, `orders.create`, `changes.request`, `advisor.use`), `PermissionSetConverter` | `tenancy/` |
| `Organization`, `OrganizationRepository` | `tenancy/` |
| `TeamInvitation`, `TeamInvitationRepository` (esquema `team_invitations`) | `team/` |
| `AppUser`: `organizationId`, permisos, `disabledAt`, `effectivePermissions()`, `isActive()`, `changePermissions`, `disable`, `assignOrganization` | `auth/` |
| `TenantContext`, `CurrentTenant` (`get()` y `require(Permission)`, este último da 403 «No tienes permiso para esta acción.») | `security/` |
| `TenantFixtures.bearer(...)`: crea usuario y sesión de cualquier organización y devuelve el Bearer para pruebas de aislamiento | `src/test/.../support/` |
| Filtro: tokens demo y sesiones adjuntan `TenantContext`; un usuario deshabilitado no autentica | `security/` |
| `GET /api/me` añade `organizationId` y `grants` | `security/MeController` |

Regla transitoria (se quita al aterrizar el relleno): un usuario sin organización equivale a la organización demo con todos los permisos.

## Reglas de aislamiento (frente de datos)

1. Todo método de repositorio de negocio recibe `organizationId`. No debe quedar ninguno que lea sin ella.
2. `suppliers.organization_id` y `payment_orders.organization_id` son obligatorios en la entidad (en la base nacen opcionales por `ddl-auto: update` y el relleno los completa).
3. El nombre de proveedor es único **por organización**, no global.
4. Una orden solo puede referir un proveedor de su misma organización. Eventos y cambios de destino se leen a través de su proveedor u orden ya verificado.
5. Las rutas internas sin petición (recuperación de revisiones atascadas, bloqueador de cambios) usan el `organization_id` de la propia orden.
6. Relleno `TenantBackfill` (`ApplicationRunner`, idempotente): asegura la fila de la organización demo y asigna `organization_id = DEMO_ID` a proveedores, órdenes y usuarios que lo tengan nulo.
7. Los datos semilla y los métodos de prueba (`SupplierService.seed(...)`) usan la organización demo por defecto.
8. Pruebas obligatorias con **dos organizaciones**: listar, leer por id, crear orden con proveedor ajeno, aprobar/rechazar, cambio de destino y eventos; todo cruzado debe dar 404 y nada debe filtrarse en listados.

## API de autenticación y equipo (frente de auth)

Errores con el formato habitual `{error:{code,message,fields[]}}`.

### `POST /api/auth/register`
Cuerpo: `email`, `password`, `displayName`, `role` (opcional) e `inviteCode` (opcional).

| Caso | Resultado |
|---|---|
| Sin `inviteCode` y `role` ausente u `owner` | Crea organización (nombre = `displayName`) y dueño. 201 |
| Sin `inviteCode` y `role` = `accountant` | 422, campo `inviteCode`: «Para registrarte como contador necesitas un código de invitación.» |
| Con `inviteCode` válido y correo igual al invitado | Crea el contador en la organización de la invitación, con los permisos de esta; consume la invitación. 201 |
| `inviteCode` desconocido, usado, revocado, vencido o de otro correo | 422, campo `inviteCode`: «El código de invitación no es válido.» (un solo mensaje para todos los casos) |

Respuesta 201 y la de `login`: `{ token, expiresAt, user, organization:{id,name}, grants:[...] }`. El `token` es un **JWT**.

### JWT
Cabecera `{"alg":"HS256","typ":"JWT"}`. Claims: `iss`=`boveda`, `aud`=`boveda-app`, `sub`=id del usuario, `org`, `role` (`owner`|`accountant`), `grants` (lista de permisos), `jti` = id de la fila de `auth_sessions`, `iat`, `exp` (12 h por defecto, `AUTH_SESSION_TTL`).
Verificación: algoritmo fijo (se rechaza `none` y cualquier otro), comparación de firma en tiempo constante, validar `exp`, `iss` y `aud`, y que la sesión `jti` siga activa (el cierre de sesión la revoca).
Compatibilidad: el filtro sigue aceptando los tokens opacos `bvs_…` ya emitidos hasta que venzan; no se emiten nuevos.

### Equipo (solo `OWNER`; 403 para contador; todo acotado a la organización del dueño)

| Ruta | Cuerpo / respuesta |
|---|---|
| `POST /api/team/invitations` | `{email, permissions:[...]}` → 201 `{id, email, permissions, code, expiresAt}`. El `code` en claro se entrega **solo aquí**. Vigencia 7 días. Permisos desconocidos → 422 en `permissions`. |
| `GET /api/team` | `{members:[{id,email,displayName,role,permissions,createdAt,active}], invitations:[{id,email,permissions,expiresAt,status}]}` con `status` = `pending`\|`accepted`\|`revoked`\|`expired`. Nunca incluye códigos. |
| `PUT /api/team/members/{id}/permissions` | `{permissions:[...]}` → 200 miembro. Solo contadores de la misma organización; el dueño no se edita (409). |
| `DELETE /api/team/members/{id}` | 204. Deshabilita al contador y cierra sus sesiones. No se puede quitar al dueño (409). |
| `DELETE /api/team/invitations/{id}` | 204. Revoca una invitación pendiente. |

Un `id` de otra organización responde 404.

### Permisos por ruta (los controladores de negocio los exigen además del rol)

| Permiso | Rutas |
|---|---|
| `suppliers.read` | `GET /api/suppliers`, `GET /api/suppliers/{id}` |
| `suppliers.create` | `POST /api/suppliers` |
| `orders.read` | `GET /api/orders`, `GET /api/orders/{id}` |
| `orders.create` | `POST /api/orders` |
| `changes.request` | `POST /api/suppliers/{id}/destination-changes` |
| `advisor.use` | `/api/advisor/*` |

Un contador sin el permiso recibe 403 con «No tienes permiso para esta acción.». Los permisos se conceden a **contadores**. Las rutas de captura (crear orden, crear proveedor, pedir cambio de destino) siguen siendo **solo del contador** (SPEC-001: el contador captura, el dueño decide), y las rutas exclusivas del dueño no cambian: el rol se comprueba además del permiso. El dueño conserva todos los permisos de lectura.

## App móvil (frente de Flutter)

- `AuthSession` añade `organization` (`id`, `name`) y `grants` (`Set<String>`). Se leen de la respuesta de login/registro y se refrescan con `GET /api/me` al restaurar la sesión. La app puede leer el claim `grants` del JWT solo como respaldo sin red; la autoridad es el servidor.
- Cada pantalla, botón o acción aparece **solo** si el rol y los `grants` lo permiten. Sin permiso no se muestra, no se deshabilita.
- Registro: sin código → cuenta de dueño; el campo «Código de invitación» es para quien se une como contador (selector «Crear mi empresa» / «Unirme con un código»).
- Pantalla **Equipo** (solo dueño): lista de miembros e invitaciones, invitar con permisos (muestra el código una sola vez y permite copiarlo), editar permisos, quitar miembro, revocar invitación.
- `ApiClient`: `register(..., {String? inviteCode})`, `team()`, `createInvitation(email, permissions)`, `updateMemberPermissions(id, permissions)`, `removeMember(id)`, `revokeInvitation(id)`.

## Reparto y propiedad de archivos

| Frente | Agente | Archivos propios |
|---|---|---|
| Datos y aislamiento | Luna 1 | `suppliers/`, `orders/`, `advisor/` (solo permisos), migración `TenantBackfill`, pruebas de dos organizaciones |
| Auth, JWT y equipo | Luna 2 | `auth/`, `security/` (filtro, JWT), `team/` (controlador, servicio) |
| App Flutter | Claude 1 | `mobile/lib`, `mobile/test`, `mobile/tool` |
| Prueba de viabilidad Tangem | Claude 2 | rama `spike/tangem-mcp`; no toca los frentes anteriores |

El orquestador corre las pruebas que necesitan sockets, revisa cada diff y ejecuta el e2e completo.

## Pendiente de decidir con el equipo
- Alcance del permiso: por función (este contrato) o también por proveedor.
- Si el dueño puede transferir la propiedad o tener varios dueños por organización (fuera de esta ola: un dueño por organización).
