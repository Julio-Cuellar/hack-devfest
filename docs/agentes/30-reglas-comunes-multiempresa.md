# Reglas comunes de la ola «multiempresa, equipo y JWT»

Orquestador: Claude (sesión principal). Rama base: `feat/multiempresa`. Contrato: `docs/integracion/contrato-multiempresa.md` (léelo primero: es la fuente de verdad). Siguen vigentes `docs/agentes/10-reglas-comunes-ola.md` y `20-reglas-comunes-login.md`, con estas diferencias.

Equipo: **Luna 1** (datos y aislamiento), **Luna 2** (auth, JWT y equipo), **Claude 1** (app Flutter) y **Claude 2** (prueba de viabilidad de Tangem, rama aparte).

## Diferencias

1. **Archivos congelados** (no los modifiques; pídelo en tu informe): `pom.xml`, `tenancy/Permission`, `PermissionSetConverter`, `Organization`, `OrganizationRepository`, `team/TeamInvitation`, `TeamInvitationRepository`, `auth/AppUser`, `auth/AuthSession`, `security/TenantContext`, `security/CurrentTenant`, `security/Role`, `common/ApiException`, `common/FieldError`, `support/*` de pruebas y los contratos de `docs/integracion/`.
2. **Tablas a limpiar** en `@BeforeEach` y `@AfterEach` de tus pruebas de integración: las que toques, en orden de dependencia (`order_events`, `payment_orders`, `supplier_events`, `supplier_destination_changes`, `suppliers`, `team_invitations`, `auth_sessions`, `app_users`, `organizations`). La base se comparte entre clases.
3. **Sandbox de los agentes Luna:** no abre sockets, así que PostgreSQL embebido no arranca y las pruebas `@IntegrationTest` fallan ahí con `Operation not permitted`. No lo intentes arreglar. Valida con `./mvnw -q -B -o -DskipTests test-compile` y ejecuta las pruebas sin base de datos. **El orquestador ejecuta las integraciones fuera del sandbox** y te devolverá lo que falle. Escribe las pruebas con extremo cuidado y relee cada helper (usa `JsonPath` con ruta exacta, nunca `split`).
4. **Commits** aunque no hayas podido ejecutar las integraciones: `test:` con las pruebas, `feat:` con la implementación. Si `git commit` falla por el sandbox, deja los cambios sin commit y dilo.
5. **Datos de prueba:** contraseñas sintéticas (`Clave-segura-2026`), correos `@empresa.mx`. Nunca imprimas contraseñas, tokens, códigos de invitación ni hashes en logs ni en mensajes de excepción.
6. **Para probar aislamiento** crea dos organizaciones y usa `TenantFixtures.bearer(...)` (sesión de cualquier organización/rol/permisos). Todo acceso cruzado debe dar **404**, nunca 403, y nada ajeno puede aparecer en un listado.
7. **TDD estricto:** pruebas primero (commit `test:`), implementación mínima (commit `feat:`), refactor.
8. Los agentes **Claude** no hacen `git add` ni commit en el árbol principal; el orquestador commitea tras revisar. Pruebas con `dart analyze <tus archivos>` y `flutter test <tus pruebas>`.
9. **Sin red:** no instales paquetes. Una excepción solo para Claude 2 (ver su encargo).
10. **Informe final** (máx. 40 líneas): qué hiciste, comandos exactos y resultado real (RED y GREEN), commits, cambios que pides a archivos congelados, riesgos y dudas, y qué quedó sin ejecutar. No inventes resultados.

## Quién es dueño de qué

| Agente | Alcance |
|---|---|
| Luna 1 | `suppliers/**`, `orders/**`, `advisor/**` (solo comprobación de permiso), nuevo `tenancy/TenantBackfill`; sus pruebas |
| Luna 2 | `auth/**` (menos las entidades congeladas), `security/BearerTokenAuthenticationFilter`, `MeController`, `LogoutController`, `SecurityConfig`, nuevo `security/Jwt*`, nuevo `team/**` (menos las entidades congeladas), `application.yml` (solo claves `boveda.auth.*`), `src/test/resources/application-test.yml`, `backend/README.md` (sección «Multiempresa y JWT»); sus pruebas |
| Claude 1 | `mobile/lib/**`, `mobile/test/**`, `mobile/tool/**` |
| Claude 2 | solo su worktree `spike/tangem-mcp` |

Los dos agentes Luna editan árboles distintos. No toques archivos del otro: si necesitas algo de su alcance, pídelo en el informe.
