# CB (Claude): pantallas de login y registro

> **Nota posterior:** el código de invitación del dueño que menciona este encargo se eliminó después, a petición del usuario. Vale `docs/integracion/contrato-login-registro.md`: el registro de dueño es un registro cualquiera.


Proyecto `mobile/` (paquete `boveda_proto`). Lee `20-reglas-comunes-login.md` y las secciones 1 y 3 de `docs/integracion/contrato-login-registro.md`, y los archivos existentes de `lib/screens` y `lib/widgets` y `test/widget_test.dart` para copiar el estilo (Material 3, español, mensajes del servidor tal cual). CA edita en paralelo `models.dart`, `api_client.dart`, `main.dart` y el estado de sesión; tú solo tocas tus archivos. **No hagas git add ni commit.** TDD: pruebas primero con RED visible, luego GREEN.

## Archivos tuyos
`lib/auth_validators.dart`, `lib/screens/login_screen.dart`, `lib/screens/register_screen.dart`, `lib/widgets/account_menu.dart` (nuevos) y `test/auth_validators_test.dart`, `test/login_screen_test.dart`, `test/register_screen_test.dart`, `test/account_menu_test.dart` (nuevos). No toques nada más.

## Dependencias
CA añade `AuthUser`, `AuthSession` y `ApiClient.register/login/logout` con las firmas del contrato. **Primero, en los primeros minutos,** crea stubs compilables de `LoginScreen`, `RegisterScreen` y `AccountMenu` con los constructores exactos del contrato (un `Scaffold` vacío) para que CA pueda enlazarlos; después desarrolla. Hasta que existan las firmas de CA, relee `models.dart`/`api_client.dart` (espera hasta ~8 min entre intentos de `dart analyze`). En tus pruebas usa `class FakeApi extends Fake implements ApiClient` y sobrescribe solo lo que uses.

## Qué construyes
- `auth_validators.dart`: funciones puras del contrato, con los **mismos mensajes** que el servidor (tabla de la sección 1). `passwordProblems` devuelve los mensajes de las reglas incumplidas (mínimo 10, máximo 72 bytes UTF-8, letras y números, distinta del correo); `validateEmail` sigue la forma `algo@dominio.tld` sin espacios y ≤ 254.
- `LoginScreen`: correo y contraseña (oculta, con botón mostrar/ocultar), «Entrar», «Crear cuenta» (abre `RegisterScreen` con `MaterialPageRoute`, pasándole `api` y `onAuthenticated`), y «Entrar en modo demostración» solo si `onDemo != null`. Valida localmente antes de llamar; guardián de doble toque con indicador de progreso; errores del servidor: 401/429/otros con su `message` tal cual en un aviso visible y `fields` bajo cada campo. Al enviar con error no borres el correo; limpia la contraseña solo tras un 401. No guardes la contraseña en ninguna parte ni la pongas en mensajes.
- `RegisterScreen`: nombre, correo, selector de rol («Contador» / «Dueño», por defecto Contador), código de invitación visible solo para «Dueño», contraseña con reglas visibles en vivo (cada regla con icono de cumplida/pendiente, también accesible por texto) y botón mostrar/ocultar; «Crear cuenta». Misma gestión de errores (`fields`: `email`, `password`, `displayName`, `role`, `inviteCode`; 403 con su `message`). Tras éxito: `onAuthenticated(session)` y `Navigator.popUntil((r) => r.isFirst)` con `mounted`.
- `AccountMenu`: `PopupMenuButton` con un avatar de iniciales; muestra nombre, correo, rol en español («Contador» / «Dueño») y «Cerrar sesión» (con confirmación breve), que llama `onSignOut`.
- Accesibilidad y teclado: `autofillHints` (`email`, `password`, `newPassword`, `name`), `keyboardType` y `textInputAction`, `Semantics` en botones, sin desbordes a 360 dp ni con teclado abierto, destinos táctiles ≥ 48 dp.

## Pruebas (con fake)
Validadores (cada regla y combinaciones); login: éxito llama `onAuthenticated` una vez aunque se toque dos veces, 401 muestra el mensaje y limpia contraseña, 429, validación local sin llamar al servidor, `onDemo` ausente/presente; registro: el campo de invitación solo aparece para «Dueño», errores por campo del servidor, 403, reglas en vivo, éxito navega; menú: datos y cierre de sesión con confirmación.

## Verificación
`dart analyze` sobre tus archivos limpio y `flutter test` de tus archivos en verde; al final, si el proyecto compila entero, globales. Informe de la regla 10 (máx. 40 líneas), con RED y GREEN reales, desviaciones del contrato y qué revisar a mano en el teléfono.
