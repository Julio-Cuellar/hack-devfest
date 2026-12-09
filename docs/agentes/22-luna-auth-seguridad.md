# LB (Luna): seguridad con sesiones

Rama `luna/auth-seguridad`. Lee `20-reglas-comunes-login.md` y las secciones 0, 1 (me, logout y autenticación de rutas) y 4 de `docs/integracion/contrato-login-registro.md`.

## Qué construyes
1. `security/BearerTokenAuthenticationFilter`: además de los tokens demo (comportamiento actual intacto), acepta un token de sesión: calcula `SessionTokens.hash(candidato)`, busca con `AuthSessionRepository.findByTokenHash`, comprueba `isActive(clock.instant())` con el `Clock authClock`. Si es válida, autentica con la autoridad `Role.authority()` del usuario. Orden: primero tokens demo, luego sesión. Token desconocido, vencido o revocado → sigue sin autenticar (el entry point responde 401 `unauthorized`). Solo consulta la base si el token empieza por `SessionTokens.PREFIX` (los demás no la tocan). El principal debe seguir siendo compatible con los controladores existentes (compruébalo con `grep` y las pruebas actuales); si necesitas el id de sesión o de usuario, expón un `Authentication` con detalles propios sin cambiar lo que ya leen los controladores. Cuida la construcción del filtro en `SecurityConfig` (ahora necesita los repositorios y el `Clock`).
2. `security/LogoutController`: `POST /api/auth/logout` autenticada → revoca atómicamente la sesión del token usado con `AuthSessionRepository.revoke` y responde 204 sin cuerpo; con token demo responde 204 sin hacer nada; sin token, 401 (lo da la cadena de seguridad). Idempotente: una sesión ya revocada no falla (ya no autentica, así que dará 401 antes de llegar).
3. `security/MeController`: añade `user` (`AuthResponses.UserResponse`) cuando la sesión es de un usuario real; `null` con token demo. Mismos `role` y `permissions` de siempre. Para obtener el usuario sin otra consulta, el filtro puede guardar el `AppUser` o su id en los detalles de la autenticación.
4. No rompas nada: las **126 pruebas actuales deben seguir verdes** (las ejecuta el orquestador; revisa a mano que no cambia el comportamiento con tokens demo).

## Pruebas que debes escribir primero
Crea usuarios y sesiones directamente con los repositorios (sin pasar por registro), con un `Clock` controlable en la prueba:
- Sesión válida da acceso a una ruta protegida y respeta el rol: sesión de dueño puede verificar un proveedor, de contador recibe 403; contador puede dar de alta proveedor, dueño 403 (usa las rutas existentes de `/api/suppliers`).
- Sesión vencida, revocada, de token desconocido, con prefijo `bvs_` pero hash inexistente, token vacío y esquema distinto de `Bearer` → 401 con el cuerpo de error habitual.
- Tokens demo siguen funcionando exactamente igual (dueño y contador) y `GET /api/me` da `user: null`; con sesión da `user` con id, correo, nombre, rol y fecha, sin ningún campo de contraseña ni hash.
- Logout: revoca (después 401 con ese token), no afecta a otra sesión del mismo usuario, 204 con demo, 401 sin token; revocación concurrente (varios logouts a la vez) no falla con 500.
- El token en claro no aparece en la base (solo su hash) y nada sensible en la salida de errores.

## Entregables
Código, pruebas, commits `test:`/`feat:`. Informe de la regla 10 (di qué integraciones quedaron sin ejecutar por el sandbox).
