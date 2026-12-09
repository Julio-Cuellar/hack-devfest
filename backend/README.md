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
| `ADVISOR_MODE` | `unavailable` (por defecto) o `local` para usar el servicio local de asesor |
| `ADVISOR_URL` | URL del servicio local (por defecto `http://127.0.0.1:8091`) |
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

## Autenticación

- `POST /api/auth/register` crea una cuenta y devuelve una sesión opaca; `POST /api/auth/login` inicia una sesión adicional. Las cuentas de contador pueden registrarse libremente; el rol dueño requiere código de invitación.
- El correo se normaliza a minúsculas. Las contraseñas se guardan con BCrypt y nunca se devuelven. Tras cinco intentos fallidos seguidos, el correo queda bloqueado durante el periodo configurado; el error `too_many_attempts` incluye `Retry-After`.
- `AUTH_SESSION_TTL` configura la vigencia de sesión (por defecto `12h`), `AUTH_OWNER_INVITE_CODE` habilita el registro de dueños, `AUTH_MAX_FAILED_ATTEMPTS` configura el máximo de fallos (por defecto `5`) y `AUTH_LOCKOUT` la duración del bloqueo (por defecto `15m`). No guardes los valores de invitación en el repositorio.
- Limitaciones de esta entrega: el límite de intentos vive en memoria por proceso; no hay verificación de correo, recuperación ni cambio de contraseña.
