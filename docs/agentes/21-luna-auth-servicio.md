# LA (Luna): registro e inicio de sesión

> **Nota posterior:** el código de invitación del dueño que menciona este encargo se eliminó después, a petición del usuario. Vale `docs/integracion/contrato-login-registro.md`: el registro de dueño es un registro cualquiera.


Rama `luna/auth-servicio`. Lee `20-reglas-comunes-login.md` y la sección 0, 1 y 4 de `docs/integracion/contrato-login-registro.md`.

## Qué construyes (paquete `mx.boveda.backend.auth`)
1. `POST /api/auth/register` y `POST /api/auth/login` exactamente como el contrato (códigos, mensajes, `fields`, 201/200/401/403/422/429).
2. `AuthService` con la lógica y `AuthController` delgado. Usa `Clock authClock` y `PasswordEncoder` de `AuthConfiguration`, y `AppUserRepository`/`AuthSessionRepository`/`SessionTokens` congelados. Lee `boveda.auth.session-ttl` (`Duration`), `owner-invite-code`, `max-failed-attempts` y `lockout` con `@Value`.
3. Validación de la petición con **todos** los errores a la vez en `fields` (usa `ApiException.validation` y `FieldError`). Recorta y pasa a minúsculas el correo. Peticiones sin cuerpo o con JSON inválido: 422 con los campos obligatorios (no 500).
4. Código de invitación del dueño: comparación de **tiempo constante** (`MessageDigest.isEqual`), mismo 403 si no coincide o no está configurado, evaluado después de validar el formato y antes de crear nada.
5. Correo duplicado: comprueba antes con `existsByEmail` y captura `DataIntegrityViolationException` de la carrera (mismo 422 «Ya existe una cuenta con ese correo.»).
6. Login: busca por correo normalizado; si no existe, ejecuta igualmente `passwordEncoder.matches` contra un hash BCrypt ficticio generado una vez al arrancar; mismo 401 en ambos casos. Crea `AuthSession` con `SessionTokens.newToken()`/`hash`, `expiresAt = ahora + ttl`, y devuelve `SessionResponse`.
7. Límite de intentos (A5) en memoria (`ConcurrentHashMap` por correo normalizado, seguro ante concurrencia, con el `Clock` inyectado): `max-failed-attempts` fallos seguidos bloquean `lockout`; bloqueado → `TooManyAttemptsException` → 429 `too_many_attempts` con `Retry-After`. Éxito reinicia. Evita crecimiento sin límite del mapa (limpia entradas vencidas).
8. Nada sensible en logs: ni correo, ni contraseña, ni token, ni código de invitación.

## Pruebas que debes escribir primero
- Registro: contador OK (201, token con prefijo `bvs_`, hash en BD distinto del token, `passwordHash` BCrypt y nunca en la respuesta); dueño con código correcto; dueño sin código (422 campo `inviteCode`); código incorrecto y registro de dueños deshabilitado (ambos 403 idéntico); cada regla de validación del contrato con su mensaje; varios errores a la vez; correo duplicado con otras mayúsculas; carrera de 8 registros simultáneos del mismo correo → un 201 y el resto 422; cuerpo vacío.
- Login: éxito crea sesión con vencimiento correcto (reloj controlado); contraseña mala y correo inexistente dan el mismo 401 y mensaje; bloqueo al 5.º fallo, `Retry-After`, el bloqueo expira al avanzar el reloj, un éxito reinicia el contador; correos inexistentes también cuentan; varias sesiones simultáneas son independientes.
- Unitarias sin base de datos para la validación y para el limitador (estas sí puedes ejecutarlas en tu sandbox).
- Para controlar el reloj en pruebas de integración, sustituye el bean con `@TestConfiguration` + `@Primary` o un `Clock` mutable propio de tu prueba.

## Entregables
Código, pruebas, commits `test:`/`feat:`, y una sección «Autenticación» en `backend/README.md` (rutas, reglas y variables `AUTH_*`; nunca valores reales). Informe de la regla 10.
