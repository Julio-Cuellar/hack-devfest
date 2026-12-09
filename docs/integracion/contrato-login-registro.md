# Contrato: login y registro de usuarios

Fuente de verdad para los agentes de la ola de autenticación. Rama `feat/login-registro` (sobre `feat/proveedores-asesor`). Si algo de aquí choca con lo que ves en el código, **gana este documento**; dilo en tu informe.

## 0. Decisiones (cerradas)

| Id | Decisión |
|---|---|
| A1 | **Sesiones con token opaco revocable**, no JWT (no hay librería ni red). Formato `bvs_` + 43 caracteres base64url. En la base solo se guarda su SHA-256 (hex). Vida: `boveda.auth.session-ttl` (12 h). |
| A2 | Los **tokens demo** (`DEMO_OWNER_TOKEN`, `DEMO_ACCOUNTANT_TOKEN`) **siguen funcionando** como hasta ahora (modo demostración). Con ellos `GET /api/me` devuelve `user: null`. |
| A3 | **Registro**: el rol `accountant` se registra libremente. El rol `owner` exige `inviteCode` igual a `boveda.auth.owner-invite-code`; si no está configurado, el registro de dueños queda deshabilitado. |
| A4 | Contraseñas con **BCrypt** (`PasswordEncoder` de `AuthConfiguration`, ya congelado). Nunca se guardan, devuelven, loguean ni aparecen en excepciones. |
| A5 | **Bloqueo por intentos**: tras `max-failed-attempts` (5) fallos de inicio de sesión para un mismo correo, el siguiente intento da 429 durante `lockout` (15 min). Un inicio correcto reinicia el contador. Cuenta también los correos que no existen (no se revela cuáles existen). |
| A6 | Sin verificación de correo, recuperación de contraseña ni cambio de contraseña en esta ola (limitaciones declaradas). |

## 1. API

Formato de error único: `{ "error": { "code", "message", "fields?" } }` con `fields` como lista `[{field, message}]`. Códigos nuevos: solo `too_many_attempts` (429). Para lo demás se reutilizan `unauthorized` 401, `forbidden` 403 y `validation_failed` 422.

### `POST /api/auth/register` (público)

```json
{ "email": "ana@empresa.mx", "password": "Clave-segura-2026", "displayName": "Ana Pérez",
  "role": "accountant", "inviteCode": "solo-para-owner" }
```

- Respuesta **201** `SessionResponse` (el usuario queda con sesión iniciada):
  `{ "token": "bvs_…", "expiresAt": "2026-12-10T05:30:00Z", "user": { "id", "email", "displayName", "role": "owner|accountant", "createdAt" } }`.
- Normalización: `email` se recorta y pasa a minúsculas; `displayName` se recorta.
- Validación (422 `validation_failed`, mensaje general «Hay datos inválidos.», `fields` con **todos** los errores):

| Campo | Regla | Mensaje |
|---|---|---|
| `email` | obligatorio, ≤ 254, forma `algo@dominio.tld` (sin espacios) | «Escribe un correo válido.» |
| `email` | ya existe | «Ya existe una cuenta con ese correo.» |
| `password` | obligatoria; ≥ 10 caracteres | «La contraseña debe tener al menos 10 caracteres.» |
| `password` | ≤ 72 bytes UTF-8 (límite de BCrypt) | «La contraseña no puede pasar de 72 bytes.» |
| `password` | al menos una letra y un dígito | «La contraseña debe incluir letras y números.» |
| `password` | no puede ser igual al correo (sin distinguir mayúsculas) | «La contraseña no puede ser tu correo.» |
| `displayName` | obligatorio, 2 a 80 caracteres tras recortar | «El nombre debe tener entre 2 y 80 caracteres.» |
| `role` | obligatorio, `owner` o `accountant` | «Elige un rol válido.» |
| `inviteCode` | si `role` = `owner` y viene vacío | «El código de invitación es obligatorio para el rol de dueño.» |

- Si `role` = `owner` y el `inviteCode` no coincide (o el registro de dueños no está configurado): **403 `forbidden`**, mensaje «El código de invitación no es válido.» (igual en ambos casos, para no revelar si está configurado). La comparación es de tiempo constante. Se evalúa **después** de la validación de formato y **antes** de crear nada.
- Carrera por el mismo correo: la restricción única de la base decide; el perdedor recibe el mismo 422 de «ya existe».

### `POST /api/auth/login` (público)

`{ "email": "…", "password": "…" }` → **200** `SessionResponse`.

- Credenciales incorrectas o correo inexistente: **401 `unauthorized`**, «Correo o contraseña incorrectos.» (idéntico en ambos casos; con correo inexistente se ejecuta igualmente una comparación BCrypt contra un hash ficticio para no filtrar por tiempo).
- Campos vacíos o `email` sin forma válida: 422 con `fields`.
- Bloqueo (A5): **429 `too_many_attempts`**, «Demasiados intentos. Intenta de nuevo en unos minutos.», cabecera `Retry-After` en segundos.
- Cada login correcto crea una sesión nueva (no revoca las anteriores).

### `POST /api/auth/logout` (autenticado)

Revoca la sesión del token usado → **204** sin cuerpo. Con un token demo no hace nada y responde 204. Después, el mismo token da 401.

### `GET /api/me` (autenticado, ya existe; se amplía)

```json
{ "role": "owner", "permissions": { "createOrder": false, "rejectOrder": true, "requestReview": true },
  "user": { "id": "…", "email": "…", "displayName": "…", "role": "owner", "createdAt": "…" } }
```

`user` es `null` con tokens demo. Los permisos salen del rol, igual que hoy.

### Autenticación de las demás rutas

`Authorization: Bearer <token>`. Se acepta, en este orden: token demo configurado, o token de sesión activo (no revocado, no vencido). Cualquier otro valor → 401 `unauthorized` («Falta el token o no es válido.»). Un token de sesión da exactamente los mismos permisos que su rol. Los controladores existentes **no cambian**.

## 2. Backend: dueños de cada pieza

Congelado en el esqueleto (no editar): `auth/AppUser`, `AuthSession`, `AppUserRepository`, `AuthSessionRepository`, `SessionTokens`, `AuthResponses`, `AuthConfiguration` (beans `Clock authClock` y `PasswordEncoder` BCrypt 10), y las claves `boveda.auth.*` de `application.yml`.

- **LA (Luna, servicio):** `POST /api/auth/register` y `POST /api/auth/login`: `auth/AuthController`, `AuthService`, validación, límite de intentos, `TooManyAttemptsException` y su manejador, DTOs de petición; pruebas `auth/*`. Las dos rutas ya están abiertas (`permitAll`) en `SecurityConfig` desde el esqueleto.
- **LB (Luna, seguridad):** `security/BearerTokenAuthenticationFilter` (acepta tokens de sesión), `POST /api/auth/logout` (`security/LogoutController`), `security/MeController` (campo `user`) y las pruebas de integración de seguridad con sesiones. Puede ajustar `SecurityConfig` solo si lo necesita; no quites las rutas públicas.

Cada agente prueba lo suyo de forma aislada: LB crea usuarios y sesiones directamente con los repositorios y `SessionTokens` (no depende de LA); LA prueba registro e inicio de sesión sin autenticación previa. El orquestador comprueba la unión.

Tablas nuevas para limpiar en `@BeforeEach` y `@AfterEach` de las pruebas que las usen: `auth_sessions` y luego `app_users` (antes de las demás, no tienen claves foráneas hacia ellas).

## 3. App Flutter: firmas congeladas

`models.dart` (dueño CA):

```dart
class AuthUser {
  final String id, email, displayName, role;   // role: 'owner' | 'accountant'
  final DateTime? createdAt;
  const AuthUser({required this.id, required this.email, required this.displayName, required this.role, this.createdAt});
  factory AuthUser.fromJson(Map<String, dynamic> json);
  Map<String, dynamic> toJson();
}
class AuthSession {
  final String token; final DateTime expiresAt; final AuthUser user;
  const AuthSession({required this.token, required this.expiresAt, required this.user});
  factory AuthSession.fromJson(Map<String, dynamic> json);
  bool get isExpired;                          // expiresAt <= ahora
}
// Session (la de me()) gana: final AuthUser? user;  (null con tokens demo; el constructor sigue aceptándolo opcional)
```

`api_client.dart` (dueño CA): no se envía la cabecera `Authorization` cuando el token está vacío.

```dart
Future<AuthSession> register({required String email, required String password, required String displayName, required String role, String? inviteCode});
Future<AuthSession> login({required String email, required String password});
Future<void> logout();                         // POST /api/auth/logout con el token del cliente; 204
```

Pantallas y widgets (dueño CB), en `mobile/lib/`:

```dart
// screens/login_screen.dart
LoginScreen({super.key, required ApiClient api, required void Function(AuthSession) onAuthenticated, VoidCallback? onDemo});
// screens/register_screen.dart
RegisterScreen({super.key, required ApiClient api, required void Function(AuthSession) onAuthenticated});
// widgets/account_menu.dart
AccountMenu({super.key, required AuthUser user, required Future<void> Function() onSignOut});   // PopupMenuButton con nombre, correo, rol y «Cerrar sesión»
// auth_validators.dart  (funciones puras, reflejan la sección 1)
String? validateEmail(String? v);
List<String> passwordProblems(String password, {String email = ''});   // vacía = válida
String? validateDisplayName(String? v);
```

- `LoginScreen` muestra «Crear cuenta» (abre `RegisterScreen` con `MaterialPageRoute`) y, solo si `onDemo != null`, «Entrar en modo demostración». Tras un registro correcto, `RegisterScreen` llama `onAuthenticated(session)` y luego `Navigator.popUntil((r) => r.isFirst)` (con `mounted`).
- Errores del servidor: `ApiException.fields` se muestran bajo su campo (`email`, `password`, `displayName`, `role`, `inviteCode`); el `message` general (401, 403, 429) se muestra tal cual en un aviso visible. Nunca se muestran ni guardan contraseñas en mensajes. Guardián de doble toque en «Entrar» y «Crear cuenta».
- `RegisterScreen`: selector de rol («Contador» / «Dueño»), el campo de código de invitación aparece solo para «Dueño»; reglas de contraseña visibles y en vivo; botón mostrar/ocultar contraseña; teclado `emailAddress`; `autofillHints` correctos.

Estado de sesión (dueño CA), `lib/auth_controller.dart`:

```dart
enum AuthStatus { restoring, signedOut, signedIn, demo }
abstract class SessionStore { Future<AuthSession?> load(); Future<void> save(AuthSession s); Future<void> clear(); }
class MemorySessionStore implements SessionStore { … }
class SecureSessionStore implements SessionStore { … }   // flutter_secure_storage; si falla al leer, devuelve null
class AuthController extends ChangeNotifier {
  AuthController({required SessionStore store, required ApiClient Function(String token) clientFor});
  AuthStatus get status; AuthSession? get session; AuthUser? get user;
  Future<void> restore();                      // sesión guardada y vigente -> me() para validarla; 401/vencida -> limpia y signedOut
  Future<void> signIn(AuthSession s);          // guarda y pasa a signedIn
  Future<void> signOut();                      // logout() al servidor si se puede (sin bloquear si falla), limpia y signedOut
  void enterDemo();                            // status = demo (flujo RoleScreen actual)
  void exitDemo();
}
```

Flujo en `main.dart`: `restoring` → spinner; `signedOut` → `LoginScreen`; `signedIn` → `OrdersScreen(api: clientFor(token), session: Session(role, permissions, user))` con `AccountMenu` en la barra y **sin** selector de rol; `demo` → `RoleScreen` como hoy (la pantalla conserva su comportamiento y gana un botón «Volver al inicio de sesión»). Si una petición de la sesión devuelve 401 (vencida o revocada), la app vuelve a `signedOut` con el aviso «Tu sesión terminó. Inicia sesión de nuevo.».

`orders_screen.dart` (dueño CA, cambio mínimo): parámetro opcional `List<Widget> extraActions = const []` que se añade al final de las acciones de la barra.

## 4. Seguridad y privacidad (aplica a todos)

- Ningún secreto en código ni en pruebas reales: usa valores sintéticos escritos en la prueba (contraseñas como `Clave-segura-2026` son ficticias).
- Los logs no incluyen correos, contraseñas, tokens ni códigos de invitación.
- La app guarda el token y el usuario solo en `flutter_secure_storage`; la contraseña nunca se guarda.
- El token en claro solo existe en la respuesta de registro/login y en el almacenamiento seguro del dispositivo.
