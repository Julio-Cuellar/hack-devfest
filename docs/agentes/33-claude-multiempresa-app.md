# Claude 1: app Flutter con organización, permisos y equipo

Trabajas en `mobile/` del árbol principal (rama `feat/multiempresa`). No hagas `git add` ni commit. Lee `30-reglas-comunes-multiempresa.md` y la sección «App móvil» y «API de autenticación y equipo» de `docs/integracion/contrato-multiempresa.md`. El backend aún no implementa el contrato: trabaja contra `FakeApi` y los JSON del contrato.

## Qué construyes (TDD: pruebas primero)
1. **Modelos y cliente:** `AuthSession` añade `organization` (`id`, `name`) y `grants` (`Set<String>`); `ApiClient.register(..., {String? inviteCode})` (solo viaja si no está vacío), `team()`, `createInvitation(email, permissions)`, `updateMemberPermissions(id, permissions)`, `removeMember(id)`, `revokeInvitation(id)`; modelos `TeamMember`, `TeamInvitation`, `TeamOverview`. Parseo tolerante: el campo `grants` ausente significa conjunto vacío salvo en tokens demo, donde la sesión demo conserva todos.
2. **Sesión:** al restaurar la sesión guardada, refresca `grants` y `organization` con `GET /api/me`; si el servidor responde 401, vuelve al login como hoy. `AuthController` expone `can(String grant)` y `isOwner`.
3. **UI condicionada:** cada pantalla, botón o acción aparece **solo** si el rol y los `grants` lo permiten (no deshabilitada: ausente). Mapa del contrato: `suppliers.read` lista y detalle de proveedores; `suppliers.create` alta; `orders.read` órdenes; `orders.create` crear orden; `changes.request` pedir cambio de cuenta; `advisor.use` asesor. Un contador sin `suppliers.read` ni `orders.read` ve un estado vacío claro, no una pantalla rota. El dueño ve todo.
4. **Registro:** selector «Crear mi empresa» / «Unirme con un código». Crear empresa pide nombre, correo y contraseña, sin rol ni código. Unirme pide además el código y el correo invitado; el error 422 en `inviteCode` se muestra bajo su campo. Se retira el selector Contador/Dueño.
5. **Pantalla Equipo** (solo dueño, entrada desde el menú de cuenta): miembros e invitaciones con su estado; invitar con selección de permisos (casillas con los seis permisos y su descripción en español); mostrar el código **una sola vez** con botón copiar y aviso de que no se vuelve a mostrar; editar permisos; quitar miembro con confirmación; revocar invitación. Estados de carga, vacío y error con reintento; sin desbordes a 360 dp; áreas táctiles de 48 dp; semántica para lectores de pantalla.
6. **e2e:** deja listo en `tool/e2e_check.dart` el bloque multiempresa (comentado con `// requiere backend multiempresa`) para que el orquestador lo active al integrar.

## Pruebas
`flutter analyze` sin incidencias en tus archivos y las pruebas de modelos, cliente, controlador de sesión, registro, equipo y la visibilidad por permisos. Informe de la regla 10.
