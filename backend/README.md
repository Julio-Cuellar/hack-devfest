# Backend de Bóveda PyME

API REST de SPEC-001: captura de órdenes con bloqueo de destinos alterados, revisión en Tangem con un solo intento activo e historial persistente. Java 21, Spring Boot 3.5, PostgreSQL, JPA (`ddl-auto=update`).

Contrato JSON, estados y secuencias: `../docs/arquitectura-backend.html` y `../plan.md`.

## Arranque sin Docker (la forma más corta, datos en memoria)

```bash
export DEMO_OWNER_TOKEN=$(openssl rand -hex 24)
export DEMO_ACCOUNTANT_TOKEN=$(openssl rand -hex 24)
export TANGEM_MODE=simulated
./mvnw spring-boot:test-run
```

Usa PostgreSQL embebido y carga la semilla (un proveedor ficticio y las órdenes A y B). Se pierde todo al detener el proceso.

## Arranque con PostgreSQL persistente

```bash
cp .env.example ../.env     # rellena DB_PASSWORD y los tokens
docker compose -f ../docker-compose.yml --env-file ../.env up -d
set -a; . ../.env; set +a
./mvnw spring-boot:run
```

## Variables de entorno

| Variable | Uso |
|---|---|
| `DB_URL`, `DB_USER`, `DB_PASSWORD` | Conexión a PostgreSQL |
| `DEMO_OWNER_TOKEN`, `DEMO_ACCOUNTANT_TOKEN` | Tokens Bearer del dueño y del contador. Vacío = nadie se autentica |
| `TANGEM_MODE` | `unavailable` (por defecto, responde 503 «Tangem pendiente de conexión») o `simulated` (siempre etiquetado «Simulación»). `real` impide el arranque hasta tener el adaptador autorizado |
| `TANGEM_OPERATION` | `review_request` o `read_only` |
| `ADVISOR_MODE` | `unavailable` (por defecto), `local` para el servicio local o `n8n` para el webhook n8n |
| `ADVISOR_URL` | URL del servicio local (por defecto `http://127.0.0.1:8091`) |
| `ADVISOR_N8N_URL`, `ADVISOR_N8N_SECRET` | URL del webhook n8n (por defecto `http://127.0.0.1:5678`) y secreto obligatorio para `ADVISOR_MODE=n8n` |
| `ADVISOR_MAX_IMAGE_BYTES` | Máximo de bytes decodificados para imágenes (por defecto 4 MiB) |
| `ADVISOR_TIMEOUT` | Tiempo máximo de espera del servicio local (por defecto `30s`) |
| `CORS_ORIGIN` | Origen del front (por defecto `http://localhost:5173`) |
| `PORT` | Puerto HTTP (por defecto 8080) |

Los tokens y contraseñas nunca se versionan.

## Asesor de créditos

El modo predeterminado `unavailable` informa que el asesor está pendiente y devuelve `503` al consultar. Para habilitar el adaptador local, arranca el servicio de `../advisor/` (escucha en `127.0.0.1:8091`) y configura `ADVISOR_MODE=local`; `ADVISOR_URL`, `ADVISOR_MAX_IMAGE_BYTES` y `ADVISOR_TIMEOUT` permiten ajustar la conexión. El servicio Node puede operar con formularios guiados sin modelo de IA.

La API del asesor no persiste mensajes, imágenes ni respuestas, y no los registra en logs ni los incluye en errores. El proceso solo envía la consulta al servicio local para obtener la respuesta.

## Pruebas

```bash
./mvnw verify    # PostgreSQL embebido, informe de cobertura en target/site/jacoco
```

## Notas para el front

- `Authorization: Bearer <token>`; el rol sale del token (`GET /api/me`).
- `amount` viaja y vuelve como texto decimal (`"1500.00"`: sin ceros de relleno por encima de 2 decimales).
- Los errores tienen siempre la forma `{ "error": { "code", "message", "fields?" }, "order?" }`.
- Mostrar `integration.label` tal cual. «Revisión solicitada» solo con `status = review_requested`.
- La semilla crea las órdenes con ids aleatorios: el front debe leer la lista, no asumir ids fijos.

## Multiempresa y JWT

- Configura `AUTH_JWT_SECRET` con al menos 32 bytes antes de arrancar. El servidor se niega a iniciar si falta o es demasiado corta. `AUTH_SESSION_TTL` define la vigencia (12 h por defecto). No guardes el secreto en el repositorio ni en logs.
- `POST /api/auth/register`: sin `inviteCode` crea una organización y una cuenta dueña. Para registrar un contador se necesita el código emitido por su dueño; el correo debe coincidir con la invitación. La invitación se consume al registrarse y solo se almacena su hash.
- `POST /api/auth/login` inicia una sesión adicional. Las respuestas entregan JWT HS256, organización y permisos. `GET /api/me` devuelve los permisos actuales de la base. Las sesiones revocadas y usuarios deshabilitados dejan de autenticar de inmediato. Se siguen aceptando tokens opacos `bvs_` emitidos antes de esta versión hasta su vencimiento; los tokens demo conservan su comportamiento.
- Equipo (solo dueño): `POST /api/team/invitations`, `GET /api/team`, `PUT /api/team/members/{id}/permissions`, `DELETE /api/team/members/{id}` y `DELETE /api/team/invitations/{id}`. El código se devuelve una vez al crearlo y la invitación vence a los siete días. Quitar a un contador revoca sus sesiones.
- Los recursos del equipo se limitan a la organización autenticada. Un identificador ajeno responde 404. Un contador recibe 403 en las rutas de equipo. Los permisos desconocidos se reportan como 422.
- El correo se normaliza a minúsculas y las contraseñas se guardan con BCrypt. Tras cinco intentos fallidos el correo se bloquea durante el periodo configurado; el error `too_many_attempts` incluye `Retry-After`. `AUTH_MAX_FAILED_ATTEMPTS` y `AUTH_LOCKOUT` ajustan esos valores.
- Limitaciones: el límite de intentos vive en memoria por proceso; no hay verificación de correo, recuperación ni cambio de contraseña.
