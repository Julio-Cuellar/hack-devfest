# Fixtures del backend

Respuestas JSON reales (cuerpo exacto) del backend REST con `TANGEM_MODE=simulated`.

| Archivo | Origen |
|---|---|
| `me_owner.json`, `me_accountant.json` | `GET /api/me` con cada rol |
| `integration.json` | `GET /api/integration/tangem` |
| `suppliers.json` | `GET /api/suppliers` |
| `orders_list.json` | `GET /api/orders` (orden B pendiente y A bloqueada, sin `events`) |
| `order_detail_a.json` | `GET /api/orders/{A}`: bloqueada, con `events` |
| `order_detail_b.json` | `GET /api/orders/{B}`: pendiente, con `events` |
| `created_order.json` | `POST /api/orders` (contador) -> 201 |
| `review_confirmed.json` | `POST /api/orders/{id}/review` (dueño) -> 200, `outcome: confirmed` |
| `rejected_order.json` | `POST /api/orders/{id}/reject` (dueño) -> 200 |
| `error_401.json` | petición sin token |
| `error_403.json` | contador intentando `review` |
| `error_409_blocked.json` | `review` sobre la orden bloqueada (incluye `order`) |
| `error_422.json` | `POST /api/orders` con importe vacío (incluye `fields`) |

Los ids, fechas y referencias (`sim-...`) son de una ejecución concreta; los tests no deben depender de sus valores salvo del id fijo del proveedor semilla.

## Regenerar

Con el backend recién arrancado (`~/.cache/boveda-demo/start.sh` o el comando de `backend/README.md`, con los tokens de `~/.cache/boveda-demo/tokens.env`):

```bash
mobile/test/fixtures/regenerate.sh
```

El script crea órdenes extra para `review` y `reject` (no toca A ni B). Después hay que reiniciar el backend para volver a tener solo A y B.

## Fixtures del contrato multiempresa (escritas a mano)

Siguen `docs/integracion/contrato-multiempresa.md`, no una ejecución del backend (que aún no lo implementa). Datos sintéticos; los tokens y el código de invitación son falsos. Se sustituyen por respuestas reales al integrar.

| Archivo | Forma |
|---|---|
| `mt_auth_session_owner.json`, `mt_auth_session_accountant.json` | respuesta de `login`/`register`: `token`, `expiresAt`, `user`, `organization`, `grants` |
| `mt_me_owner.json`, `mt_me_accountant.json` | `GET /api/me` con `organizationId` y `grants` |
| `mt_me_demo.json` | `GET /api/me` con token demo: sin `user` ni `grants` |
| `mt_team.json` | `GET /api/team` |
| `mt_invitation_created.json` | `POST /api/team/invitations` -> 201 (con `code`) |
| `mt_member.json` | `PUT /api/team/members/{id}/permissions` -> 200 |
