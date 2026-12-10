# Luna 2: autenticación con JWT, registro por invitación y equipo

Rama `luna/mt-auth`. Lee `30-reglas-comunes-multiempresa.md`, `docs/integracion/contrato-multiempresa.md` (sección «API de autenticación y equipo» y «JWT») y, como base, `contrato-login-registro.md`.

## Qué construyes
1. **JWT HS256 sin dependencia nueva** (`security/JwtService` o similar): emitir y verificar con `javax.crypto.Mac` y Jackson, base64url sin relleno. Algoritmo fijo (rechaza `none` y cualquier otro), firma comparada con `MessageDigest.isEqual`, valida `exp`, `iss`=`boveda` y `aud`=`boveda-app`, rechaza tokens con más o menos de 3 partes y cabeceras raras. Claims: `sub`, `org`, `role`, `grants`, `jti` (= id de `auth_sessions`), `iat`, `exp`. La clave sale de `boveda.auth.jwt-secret` (`AUTH_JWT_SECRET`); menos de 32 bytes o ausente: el servidor **no arranca** con mensaje claro. Añade el valor de prueba en `src/test/resources/application-test.yml` para que **todas** las pruebas de integración arranquen.
2. **Filtro:** acepta el JWT (verifica, carga la sesión `jti` y exige que siga activa y que el usuario esté activo) **y** los tokens opacos `bvs_` ya emitidos hasta que venzan; los tokens demo siguen igual. El `TenantContext` se construye **desde la base** (usuario, organización y permisos actuales), no desde los claims del token.
3. **Registro y login** según el contrato: sin código crea organización y dueño; con `inviteCode` válido y correo coincidente crea contador con los permisos de la invitación y consume la invitación; contador sin código: 422 en `inviteCode`; código inválido en cualquiera de sus formas: un solo mensaje. Respuesta con `token` (JWT), `expiresAt`, `user`, `organization:{id,name}` y `grants`. Crear organización, usuario y consumir invitación en **una sola transacción**. El código de invitación se guarda solo como hash (`SessionTokens.hash` o equivalente SHA-256) y se compara sin filtrar tiempos.
4. **Login** rechaza a un usuario deshabilitado con el mismo 401 genérico. `logout` sigue revocando la sesión.
5. **Equipo** (`team/`): las cinco rutas del contrato, solo `OWNER`, acotadas a su organización (id ajeno: 404). Genera el código de invitación con `SecureRandom` (≥ 32 bytes de entropía, prefijo `bvi_`), vigencia 7 días con `Clock authClock`. Revocar o deshabilitar a un contador **cierra sus sesiones**. No se puede quitar ni editar al dueño (409). Permisos desconocidos: 422 en `permissions`.
6. `GET /api/me` añade `organization:{id,name}` (conserva `organizationId` y `grants`). Para la organización demo, el nombre es «Organización demo».
7. `backend/README.md`: sección «Multiempresa y JWT» (rutas, reglas, `AUTH_JWT_SECRET`; nunca valores reales).

## Pruebas que escribes primero
- JWT unitarias (sin base): ida y vuelta, firma alterada, `alg:none`, otro algoritmo, expirado, `iss`/`aud` incorrectos, partes de más o de menos, clave corta que impide arrancar.
- Integración: el JWT autentica y `/api/me` refleja los permisos **actuales** de la base (cambia permisos y el siguiente request ya lo ve); sesión revocada con JWT vigente da 401; usuario deshabilitado con JWT vigente da 401; token `bvs_` anterior sigue valiendo; dueño crea organización; contador sin código 422; con código se une con los permisos de la invitación; código usado/revocado/vencido/de otro correo da el mismo 422; carrera de dos registros con el mismo código: uno 201 y otro 422; equipo: un dueño de la organización B no ve ni edita miembros de A (404); contador recibe 403 en todas las rutas de equipo; quitar miembro cierra sus sesiones; nunca se devuelve un código salvo al crearlo.
- Las pruebas sin base de datos las puedes ejecutar tú; las de integración las corre el orquestador.

## Entregables
Código, pruebas, commits `test:`/`feat:`, README, y el informe de la regla 10.
