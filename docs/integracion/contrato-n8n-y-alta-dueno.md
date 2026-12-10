# Contrato: asesor en n8n y alta de datos por el dueño

Rama base `feat/multiempresa`. Orquesta: Claude (sesión principal). Decisión del usuario, que cambia SPEC-001 y debe confirmar el equipo (AGENTS.md).

## A. El dueño también da de alta proveedores y órdenes

Hoy solo el contador puede (`@PreAuthorize("hasRole('ACCOUNTANT')")` y `!owner` en `/me`). Una cuenta de dueño nueva no puede generar ningún dato. Cambio:

| Ruta | Antes | Ahora |
|---|---|---|
| `POST /api/suppliers` | solo contador | dueño **o** contador con `suppliers.create` |
| `POST /api/orders` | solo contador | dueño **o** contador con `orders.create` |
| `POST /api/suppliers/{id}/destination-changes` | solo contador | **sin cambios** (queda para contador) |

Sin cambios: verificar/rechazar proveedor, rechazar orden y **pedir revisión** siguen siendo solo del dueño; el destino registrado se sigue tomando del catálogo y guardando con la orden; una orden bloqueada jamás invoca Tangem; aislamiento por organización (404 cruzado). `GET /api/me` → `permissions.createOrder = true` también para el dueño. El dueño ve la alta de proveedor y «Nueva orden» en la app según sus `grants`, ya no según el rol.

## B. El asesor de crédito corre en n8n

Cadena: **app → backend Spring (`/api/advisor/*`) → n8n (webhook) → Anthropic**. El teléfono nunca habla con n8n. La clave de Anthropic vive **solo en una credencial de n8n que el usuario pega en la interfaz de n8n**. Nadie, agente incluido, lee los archivos locales de claves del usuario ni escribe esa clave en archivos, variables, registros o commits.

### Backend (`ADVISOR_MODE=n8n`)
- `boveda.advisor.mode=n8n`; `boveda.advisor.n8n.url` (env `ADVISOR_N8N_URL`, defecto `http://127.0.0.1:5678`); `boveda.advisor.n8n.secret` (env `ADVISOR_N8N_SECRET`, obligatorio en este modo: sin él el servidor no arranca, no hay valor por defecto).
- `POST {url}/webhook/boveda-advisor` con el JSON de `AdvisorRequest` tal cual (igual que el modo `local` hacia `/advise`), encabezado `X-Boveda-Secret: <secret>`, `Content-Type: application/json`.
- Respuesta 200: el mismo JSON que hoy devuelve `/advise` del servicio Node: `{action, text, semaphore, kind, warnings}`. Respuesta 400: `{error:{code:"validation_failed", message, fields:[{field,message}]}}` (mismo formato que el Node). Cualquier otro estado, tiempo agotado o JSON inválido → `AdvisorNotConnectedException` (503 «Asesor pendiente de conexión»).
- `GET {url}/webhook/boveda-advisor-health` con el mismo encabezado → `{ok:true, llm:boolean}`; `llm=true` solo si la credencial de Anthropic existe y responde. `AdvisorStatus` igual que en `local`: `connected` con `llm` verdadero → «Asesor conectado»; `connected` sin `llm` → «Asesor sin modelo de IA: solo formulario guiado»; si falla → `pending`.
- Los modos `unavailable` y `local` siguen igual.

### n8n (`advisor/n8n/`)
- `docker-compose.yml`: imagen oficial `n8nio/n8n`, solo `127.0.0.1:5678`, volumen con nombre, sin guardar ejecuciones (`EXECUTIONS_DATA_SAVE_ON_SUCCESS=none`, `..._ON_ERROR=none`, `..._MANUAL_EXECUTIONS=false`), telemetría y diagnósticos desactivados, sin enlace a la red de otros contenedores.
- Un workflow importable `boveda-advisor.workflow.json` con dos webhooks (`POST boveda-advisor`, `GET boveda-advisor-health`), ambos con credencial *Header Auth* (`X-Boveda-Secret`); el secreto lo genera el orquestador en `~/.cache/boveda-demo/tokens.env` como `ADVISOR_N8N_SECRET`.
- Credencial de Anthropic: se importa **vacía/placeholder** (`REEMPLAZAR`) y enlazada a los nodos del LLM; el usuario sustituye el valor en la interfaz de n8n.
- El formulario guiado (`form`) **no usa LLM** y debe responder aunque la clave no esté puesta. Texto e imagen sin clave → respuesta del flujo determinista/plantilla o «pide el formulario», nunca un 500.
- Los nodos Code se generan con `advisor/scripts/empaquetar.js` a partir de los módulos probados (no se editan a mano), con una variante para webhook (la entrada es el cuerpo del webhook, no Telegram). Nombres fijos de nodos: `Webhook`, `Validar`, `Extraer foto`, `Extraer texto`, `Leer CETES`, `Procesar`, `¿Responder directo?`, `Redactar (LLM)`, `Elegir respuesta`, `Armar respuesta`, `Responder`. La lógica de validación y `mapResult` sale de `advisor/src/app.js`.
- Privacidad: no se guardan fotos ni textos; el log solo lleva fecha, tipo, semáforo y estado SIPRES.

### App
Sin pantalla nueva. El estado del asesor ya sale de `GET /api/advisor/status`; la app debe distinguir con claridad: sin conexión (503), conectado sin modelo (solo formulario) y conectado con modelo.

## C. Reparto

| Agente | Rama / árbol | Alcance |
|---|---|---|
| Luna 1 | `luna/n8n-backend` | backend `advisor/**` (modo `n8n`), `application.yml` (claves `boveda.advisor.n8n.*`), README del backend; sus pruebas |
| Luna 2 | `luna/alta-dueno` | backend `suppliers/**`, `orders/**`, `MeController`, sus pruebas; actualizar la tabla de permisos del contrato multiempresa |
| Claude 1 | `claude/n8n-flujo` | `advisor/n8n/**` salvo `nodos/` (compose, workflow JSON, credenciales, arranque y prueba contra un n8n real) |
| Claude 2 | `claude/app-alta-asesor` | `mobile/lib/**`, `mobile/test/**` |
| Claude 3 | `claude/n8n-nodos` | `advisor/flujo/**`, `advisor/scripts/**`, `advisor/n8n/nodos/**`, `advisor/*.test.js` (variante webhook de los nodos Code) |

Reglas: `docs/agentes/30-reglas-comunes-multiempresa.md` (TDD, sandbox, informe de la regla 10, nada de secretos). Los Claude no commitean; los Luna commitean `test:`/`feat:` en su rama. Cada uno edita solo lo suyo.
