# Plan: Backend de Bóveda PyME (v0.2, alineado a SPEC-001)

**Fecha:** 2026-12-09 · **Corte:** 16:30 CDMX · **Entrega:** 17:30 CDMX (a confirmar con la organización)
**Reemplaza:** v0.1 (GraphQL, WebSockets, Spring Modulith), que no alcanza para hoy.
**Fuentes:** `SPEC-001-mvp.md`, reporte del frontend, `PROMPT-EQUIPO-3-Boveda-PyME.md`
**Documento hermano:** `docs/arquitectura-backend.html` (contrato JSON por ruta, diagramas de secuencia, ER y estados)

## Estado verificado hoy

| Pieza | Estado | Evidencia |
|---|---|---|
| Frontend | Rama `feat/frontend-diseno`, commit local `ac01745`: compila, diseño 1.1, recorre órdenes A y B con mock. A queda bloqueada visualmente; el doble clic en B registra una sola solicitud en el mock | Reporte del frontend. **No verificado aquí**: el commit no está en GitHub ni en este clon (solo existe `main`, `173a28b`) |
| Backend | No existe código ejecutable | Verificado en el clon: sin `pom.xml`, `package.json` ni `.java` |
| PostgreSQL | Sin configurar | Verificado |
| Tangem | Sin confirmar operación, wallet, red ni entorno | Pendiente con la mesa técnica |

## Alcance de hoy

Dentro: API de órdenes, permisos por rol e historial persistente, exactamente como la define SPEC-001, con Java 21, Spring Boot, PostgreSQL y JPA.

Fuera: GraphQL, WebSockets, Spring Modulith, roles adicionales, alta y verificación de proveedores, cambio de cuenta de proveedor, endpoint para verificar intentos inciertos, firma o envío de fondos. Cualquier cambio de stack o merge se decide después de acordar el alcance.

**Sobre el tiempo:** esta API mínima alcanza antes de las 17:30; el plan v0.1 no. Si a las 16:30 captura, lectura y rechazo no pasan sus pruebas, la demo sigue con el mock actual, etiquetado, y el backend se muestra como avance.

## Contrato mínimo

Base `/api`, JSON, camelCase, `Authorization: Bearer <token>`. Valores de `status` y `type` en minúsculas con guion bajo.

| Ruta | Rol | Resultado |
|---|---|---|
| `GET /api/me` | ambos | `{ role, permissions }` |
| `GET /api/integration/tangem` | ambos | `{ status: not_connected \| simulated \| connected, label, operation, network }` |
| `GET /api/suppliers` | ambos | `{ items: [{ id, name, network, asset, registeredDestination }] }` |
| `POST /api/orders` | `accountant` | Cuerpo `{ supplierId, amount, requestedDestination }`. `201` con la orden en `pending` o `blocked`; `422` con `fields` |
| `GET /api/orders` | ambos | `{ items }`, más reciente primero |
| `GET /api/orders/{id}` | ambos | Orden con ambos destinos, importe, red, activo, estado, motivo y `events` |
| `POST /api/orders/{id}/reject` | `owner` | Cuerpo `{ reason }`. `200` con la orden `rejected`; solo desde `pending` |
| `POST /api/orders/{id}/review` | `owner` | Sin cuerpo. `200 { order, outcome, integration, result? }` con `outcome` = `confirmed`, `read_only`, `failed` o `uncertain` |

Orden: `{ id, supplier{id,name}, amount, network, asset, requestedDestination, registeredDestinationSnapshot, status, reason, reviewAttemptId, createdAt, updatedAt, events? }`. Evento: `{ id, type, reason, integrationReference, integrationMode, createdAt }`.

Errores con un solo formato, `{ error: { code, message, fields? }, order? }`:

| HTTP | `code` | Cuándo |
|---|---|---|
| 401 | `unauthorized` | Token ausente o inválido |
| 403 | `forbidden` | El rol no puede la acción |
| 404 | `not_found` | Orden o proveedor inexistente |
| 409 | `invalid_state` | Estado incompatible: bloqueada, en curso, doble clic, rechazo fuera de `pending` |
| 422 | `validation_failed` | Datos inválidos |
| 503 | `tangem_not_connected` | «Tangem pendiente de conexión»; la orden sigue `pending` |

Los JSON completos de cada respuesta están en el documento hermano.

## Modelo de datos

Las tres tablas de SPEC-001, con UUID, claves foráneas y fechas con zona horaria:

- `suppliers(id, name, network, asset, registered_destination)`
- `payment_orders(id, supplier_id, amount numeric, network, asset, requested_destination, registered_destination_snapshot, status, reason, review_attempt_id, created_at, updated_at)`
- `order_events(id, order_id, type, reason, created_at, integration_reference)`

**Adición propuesta (requiere aprobación):** `order_events.integration_mode` (`real` o `simulated`, nulo si no aplica), para que el historial identifique la simulación.

## Reglas

```mermaid
stateDiagram-v2
    [*] --> pending: POST /api/orders (destino coincide)
    [*] --> blocked: POST /api/orders (destino distinto)
    pending --> blocked: revalidación falla
    pending --> review_in_progress: review (UPDATE condicional)
    review_in_progress --> review_requested: Tangem confirma
    review_in_progress --> pending: fallo confirmado o solo lectura
    review_in_progress --> review_unconfirmed: resultado incierto
    pending --> rejected: reject
```

1. **Orden A:** el destino solicitado se compara con la copia del registrado. Si difiere, se guarda `blocked` con motivo y eventos `order_created` y `order_blocked`. `review` sobre una orden bloqueada responde `409` y el puerto Tangem recibe cero llamadas.
2. **Orden B:** solo el token `owner` solicita revisión. El servidor usa los datos persistidos y vuelve a verificar el destino antes de llamar.
3. **Un solo intento activo:** `UPDATE payment_orders SET status='review_in_progress', review_attempt_id=:uuid WHERE id=:id AND status='pending'`; si afecta 0 filas, `409`. La llamada a Tangem va fuera de la transacción; el resultado se guarda en una segunda transacción junto con su evento.
4. **Recarga:** lectura siempre desde la base; decisión y eventos sobreviven.
5. **Rechazo:** solo desde `pending`, con motivo.
6. **Tangem** (`TANGEM_MODE`):
   - `unavailable`: `503 tangem_not_connected`, evento `review_unavailable`, la orden sigue `pending`.
   - `simulated`: flujo completo con `integration.mode = simulated`; la UI muestra «Simulación».
   - `real`: adaptador MCP, solo cuando la mesa técnica apruebe operación y entorno.
   - Si la operación autorizada es de solo lectura (`TANGEM_OPERATION=read_only`), se registra el resultado en el historial, la orden conserva `pending` y la respuesta lo dice con `outcome: read_only`. Eso demuestra que Tangem aceptó la consulta, no que se creara una solicitud.
7. **Identificación:** `DEMO_OWNER_TOKEN` y `DEMO_ACCOUNTANT_TOKEN` por entorno, fuera del repositorio. Sin token válido no se alcanza el puerto Tangem.
8. **Arranque:** los intentos `review_in_progress` de más de 60 s pasan a `review_unconfirmed`. La verificación posterior la hace el equipo.

## Tareas

| # | Hora | Tarea | Responsable (SPEC-001) | Validación |
|---|---|---|---|---|
| B1 | 15:20–15:45 | Proyecto Spring Boot (Java 21, Maven: `web`, `data-jpa`, `postgresql`, `security`, `validation`), `docker-compose.yml` con PostgreSQL, entidades, semilla (proveedor y órdenes A y B creadas por el servicio) | Persona 2 | `docker compose up -d` y `./mvnw -q -DskipTests package`; la semilla carga |
| B2 | 15:45–16:15 | Filtro de token y roles, `GET` de proveedores y órdenes, `POST /api/orders` con validación y bloqueo, `reject`, historial | Persona 2 | Pruebas: captura A (`blocked`) y B (`pending`), `422`, `403`, rechazo, recarga |
| B3 | 16:15–16:45 | `review`: reclamo atómico, revalidación, puerto Tangem (`unavailable`, `simulated`), resultados y eventos, recuperación al arrancar | Persona 2, con Persona 3 para el puerto | Prueba de A con `never()` sobre el puerto; prueba concurrente: una respuesta `200`, el resto `409`, una llamada |
| — | **16:30** | **Punto de decisión** y revisión de `integracion` | Equipo | Si B2 no está en verde, demo con el mock etiquetado |
| B4 | 16:45–17:10 | CORS, conectar el cliente del front a este contrato, ensayo del recorrido A y B | Miguel con Persona 2 | Recorrido completo contra el backend |
| B5 | 17:10–17:30 | README de arranque, clon limpio, ensayo final | Persona 3 | Otra persona reproduce A y B desde un clon limpio |
| T | en paralelo | Operación, wallet y red de Tangem con la mesa técnica; adaptador MCP real si se autoriza; evidencia para Kaggle | Persona 3 | Registrar quién confirmó y qué queda pendiente |

Configuración (sin versionar): `DB_URL`, `DB_USER`, `DB_PASSWORD`, `DEMO_OWNER_TOKEN`, `DEMO_ACCOUNTANT_TOKEN`, `TANGEM_MODE`, `TANGEM_OPERATION`, `CORS_ORIGIN`.

## Validación

```bash
docker compose up -d
./mvnw -q verify
./mvnw spring-boot:run
```

## Pruebas de aceptación de SPEC-001

| Aceptación | Prueba en el backend | Evidencia hoy |
|---|---|---|
| Mismo proveedor, red, activo e importe; solo cambia el destino | Semilla A y B | Pendiente |
| Destino alterado: ambos destinos, motivo guardado, nunca llama al MCP | Aceptación con `never()` | Front con mock (reporte); servidor pendiente |
| Destino coincidente: se guarda, el dueño solicita, el historial registra resultado real o pendiente | Aceptación con simulador y con `unavailable` | Pendiente |
| Dos clics, como máximo una solicitud activa | Prueba concurrente | Front con mock (reporte); servidor pendiente |
| Tras recargar se conservan decisión y eventos | Consulta desde transacción nueva y tras reiniciar | Pendiente |

## Riesgos

| Riesgo | Prob. | Mitigación |
|---|---|---|
| El contrato no coincide con `src/api/client.ts` (no lo he visto) | Alta | Contrastar hoy y ajustar un mapeo en el cliente del front, sin ampliar el backend |
| Sin acceso a Tangem | Alta | `unavailable` y `simulated`, siempre etiquetados |
| Tiempo | Alta | Corte a las 16:30; mock listo |
| Demo desplegada que alcanza el MCP sin autenticación | Alta | Tokens por entorno; sin token no hay llamada |
| Formato del destino depende de la red | Media | Validador por red; tipo EVM por defecto hasta confirmar |
| Caída con la orden en `review_in_progress` | Media | Recuperación al arrancar (60 s) |
| Docker o PostgreSQL no disponibles en la máquina de la demo | Media | PostgreSQL local, mismo esquema |

## Decisiones que se necesitan hoy

1. Aprobar la API REST de SPEC-001 como alcance de hoy y dejar GraphQL y WebSockets para después. *(Miguel y Persona 2)*
2. Identificación de contador y dueño: dos tokens demo por entorno y un selector de rol en el front. *(Miguel y Persona 2)*
3. Dónde corren API y PostgreSQL: local con Docker Compose o desplegados. *(Persona 2)*
4. Operación, wallet y red de Tangem; mientras tanto `simulated` o `unavailable`. *(Persona 3 con la mesa técnica)*
5. Agregar `order_events.integration_mode`. *(Persona 2)*
6. Subir `feat/frontend-diseno` o compartir `ac01745` para validar nombres de campos. *(Miguel)*
7. Confirmar la hora de entrega, asumida en 17:30 CDMX. *(Miguel con la organización)*

## Pendiente de verificar

- Código del frontend (`src/api/client.ts`, `src/mocks/data.ts`, `src/pages/`) y el commit `ac01745`: no están en este clon.
- Si el recorrido y el doble clic reportados funcionan: solo existe el reporte.
- Nombres de campos entre el mock y este contrato.

**Esperando confirmación:** no se ha creado el proyecto Spring ni código. ¿Apruebas este alcance para empezar con B1?
