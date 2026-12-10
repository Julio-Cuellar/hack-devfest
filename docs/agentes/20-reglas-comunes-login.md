# Reglas comunes de la ola «login y registro»

Orquestador: Claude (sesión principal). Rama base: `feat/login-registro`. Contrato: `docs/integracion/contrato-login-registro.md` (léelo primero; es la fuente de verdad). Las reglas de `docs/agentes/10-reglas-comunes-ola.md` siguen vigentes, con estas diferencias.

Equipo: 2 agentes Luna (ChatGPT, backend: **LA** servicio de registro/login, **LB** seguridad y sesiones) y 2 agentes Claude (Flutter: **CA** datos y estado de sesión, **CB** pantallas).

## Diferencias respecto a la ola anterior

1. **Archivos congelados** (no los modifiques; si necesitas un cambio, pídelo en tu informe): `pom.xml`, `application.yml`, `auth/AppUser`, `auth/AuthSession`, `auth/AppUserRepository`, `auth/AuthSessionRepository`, `auth/SessionTokens`, `auth/AuthResponses`, `auth/AuthConfiguration`, `security/Role`, `common/ApiException`, `common/FieldError`, `support/*` de pruebas y los contratos de `docs/integracion/`.
2. **Tablas a limpiar** en `@BeforeEach` y `@AfterEach` de tus pruebas de integración, en este orden: `auth_sessions`, `app_users`, y después las de la ola anterior (`order_events`, `payment_orders`, `supplier_events`, `supplier_destination_changes`, `suppliers`) solo si tu prueba las toca.
3. **Sandbox de los agentes Luna:** no permite abrir sockets, así que **PostgreSQL embebido no arranca** y las pruebas `@IntegrationTest` fallan en tu entorno con `Operation not permitted`. No pierdas tiempo intentando arreglarlo. Valida con `./mvnw -q -B -o -DskipTests test-compile` (debe pasar) y ejecuta las pruebas que no necesiten base de datos (unitarias puras, sin `@IntegrationTest`). **El orquestador ejecuta las integraciones fuera del sandbox** y te las devolverá si fallan. Por eso: escribe las pruebas con extremo cuidado y relee cada helper; la ola anterior falló una vez por un helper que leía el `id` equivocado de un JSON (usa `JsonPath` con la ruta exacta, no `split`).
4. **Haz tus commits aunque no hayas podido ejecutar las integraciones:** `test:` con las pruebas, `feat:` con la implementación, y di en el informe qué quedó sin ejecutar.
5. **Contraseñas y tokens en pruebas:** valores sintéticos (`Clave-segura-2026`). Nunca imprimas contraseñas, tokens ni hashes en logs o mensajes de excepción.
6. Los agentes Claude **no hacen commit** ni `git add`; trabajan sobre `mobile/` en el mismo árbol, cada uno en sus archivos. Pruebas: `dart analyze <tus archivos>` y `flutter test <tus pruebas>`; evita los comandos globales hasta el final.

## Quién es dueño de qué

| Agente | Alcance (archivos nuevos o editables) |
|---|---|
| LA | `auth/AuthController`, `AuthService`, validación, límite de intentos, `TooManyAttemptsException` + manejador, DTOs de petición; pruebas `auth/*` |
| LB | `security/BearerTokenAuthenticationFilter`, `security/LogoutController` (nuevo), `security/MeController`, ajustes mínimos a `security/SecurityConfig`; pruebas de integración de seguridad |
| CA | `mobile/lib/models.dart`, `api_client.dart`, `auth_controller.dart` (nuevo), `main.dart`, `screens/role_screen.dart`, `screens/orders_screen.dart` (solo `extraActions`), y sus pruebas (`models_test`, `api_client_test`, `widget_test`, `auth_controller_test` nuevo) |
| CB | `mobile/lib/screens/login_screen.dart`, `register_screen.dart`, `widgets/account_menu.dart`, `auth_validators.dart` (nuevos) y sus pruebas |
