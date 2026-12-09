# Bóveda PyME: producto completo

Rama `feat/producto-final`. Une el rediseño final (`feat/rediseno-final`, `0c2d4bf`) con el API de `feat/backend-rest` (`cf425bd`) y conecta el frontend al API real.

## Qué es real y qué no

| Parte | Estado |
|---|---|
| Frontend con el diseño acordado | Real. Mismas pantallas del rediseño final |
| API REST (Spring Boot 3.5, Java 21) | Real. Rutas `/api/me`, `/api/suppliers`, `/api/orders`, `/reject`, `/review`, `/api/integration/tangem` |
| PostgreSQL | Real. Órdenes, decisiones e historial persisten al recargar y al reiniciar el API |
| Bloqueo por destino alterado | Real, en el servidor. Una orden bloqueada nunca llama a Tangem |
| Roles | Reales. El rol sale del token: el contador captura; el dueño rechaza y solicita revisión |
| Tangem | Revisión **emulada y rotulada** (`TANGEM_MODE=simulated`), aceptada por el staff. Conexión real con el MCP oficial de Tangem demostrada con una lectura: ver [docs/evidencia-tangem-mcp.md](docs/evidencia-tangem-mcp.md) |
| Datos | Ficticios: proveedor, destinos y fondos de prueba. La banda «Datos ficticios de demostración» se muestra siempre |

## Levantar todo con un comando

Requisitos: Java 21, Node.js ≥20.19 o ≥22.12, y Docker o un PostgreSQL propio.

```sh
# Con Docker (crea PostgreSQL con docker compose)
scripts/producto.sh

# Con un PostgreSQL existente
DB_URL=jdbc:postgresql://localhost:5432/boveda DB_USER=boveda DB_PASSWORD=*** scripts/producto.sh
```

Al terminar imprime la URL de la app (`http://localhost:4173`), la del API (`http://localhost:8080`) y los códigos de acceso del dueño y del contador. Los códigos se generan en cada arranque y no se guardan en el repo.

## Recorridos

1. Entrar con el código del **dueño**. La bandeja trae dos órdenes de Distribuidora Norte.
2. **Orden A**: abrir la orden Bloqueada. Muestra el motivo y «2 de 40 caracteres no coinciden»; no ofrece revisión.
3. **Orden B**: abrir la orden Pendiente y pulsar «Solicitar revisión». Queda «Revisión solicitada (simulación)» con referencia `sim-…`.
4. Recargar: ambas decisiones siguen visibles.
5. Salir y entrar con el código del **contador**. En «Nueva orden», un destino igual al registrado queda Pendiente; uno distinto queda Bloqueado.

## Verificación hecha (9 dic 2026, 16:45)

Con `scripts/producto.sh` contra PostgreSQL 16, Tangem simulado y Chrome automatizado:

| Comprobación | Resultado |
|---|---|
| Código incorrecto | Rechazado: «Código de acceso incorrecto» |
| Orden A | Bloqueada, 2 de 40 diferencias, sin botón de revisión; igual tras recargar |
| Orden B con doble clic | Una sola «Solicitud de revisión iniciada»; «simulación» visible; igual tras recargar |
| Contador, destino igual | Orden Pendiente |
| Contador, destino distinto | Orden Bloqueada |
| `npm run build` | Sin errores |

Los únicos errores de consola son los 401 esperados: la comprobación de servicio sin sesión y el código incorrecto.

## Cambios sobre las ramas existentes

- `src/api/client.ts`: implementación `api` contra el backend (tokens Bearer, mapeo de estados, eventos y errores). El mock queda intacto y sigue siendo el modo por defecto.
- `src/App.tsx`: la banda de datos ficticios también aparece en modo API.
- `backend/`, `docker-compose.yml`, `plan.md` y `docs/` del backend: copiados sin cambios de `feat/backend-rest`.
- `scripts/producto.sh` y este archivo: nuevos.

Ninguna rama existente se modificó.

## Pendiente

- Adaptador real de Tangem MCP, con la operación y la red que autorice la organización.
- URL pública HTTPS (frontend y API) para el QR y la prueba en iPhone y Android.
- El servidor no guarda nombres de personas: el historial muestra «Contador» y «Dueño» según el rol.
