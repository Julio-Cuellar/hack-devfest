# hack-devfest

## Bóveda PyME

Base local para el DevFest. El objetivo del equipo es construir una bandeja para capturar, revisar y conservar decisiones sobre órdenes de pago a proveedores. Esta base incluye el frontend (landing, entrada a la demo, captura, bandeja y detalle) con un mock en memoria. El API, PostgreSQL y la integración con Tangem están pendientes.

## Iniciar

Usen Node.js 22.12 o posterior y npm desde la carpeta del proyecto. La base también admite Node.js 20 a partir de 20.19. Se comprobó con Node.js 24.

```sh
npm ci
npm run dev
```

Abran la URL que indique Vite. Para verificar TypeScript y compilar, ejecuten `npm run build`.

Si el repositorio del equipo ya tiene una app, partan de la app existente. Si está vacío, una sola persona incorpora esta base y comparte el primer commit. Cada integrante crea su rama desde ese commit.

## Reproducir la demo con datos de ejemplo (mock)

Hoy el frontend usa un mock en memoria (`src/api/client.ts`). No hay servidor, base de datos ni Tangem conectados, y los datos se pierden al recargar la página. Todo es ficticio y la revisión se detiene antes de firmar o enviar fondos.

1. `npm ci` y `npm run dev`; abran la URL que indique Vite.
2. Pulsen **Abrir demo**, elijan un rol y escriban el código de acceso del mock: `demo`. El selector de rol está marcado «Demo» y no es un control de seguridad.
3. La bandeja trae dos órdenes del mismo proveedor, importe, activo y red. Solo cambia el destino solicitado.

**Orden A, destino alterado.** Con cualquier rol, abran «Ver detalle» en la orden **Bloqueada**. Debe verse el motivo del bloqueo, ambos destinos completos con el carácter distinto subrayado («1 de 40 caracteres no coinciden») y ninguna acción de revisión ni de rechazo.

**Orden B, destino coincidente.** Entren como **Dueño**, abran la orden **Pendiente** y pulsen «Solicitar revisión». Antes de pulsar, el bloque plegable «Controles de ejemplo (solo mock)», al final de la pantalla, permite elegir el resultado:

| Resultado del mock | Qué debe verse |
| --- | --- |
| Tangem pendiente de conexión (por defecto) | Aviso «Tangem pendiente de conexión»; la orden sigue pendiente. |
| Revisión solicitada (simulación) | Distintivo, aviso y evento del historial rotulados como simulación; no es confirmación de Tangem. |
| Fallo confirmado | La orden vuelve a pendiente y se puede reintentar. |
| Resultado incierto | «Sin confirmar»; no se habilita otro intento. |

Un doble clic en «Solicitar revisión» deja un solo «Solicitud de revisión iniciada» en el historial.

**Capturar órdenes nuevas.** Como **Contador**, en «Nueva orden», el destino registrado del proveedor de ejemplo es `0x5aAeb6053F3E94C9b9A09f33669435E7Ef1BeAed` (ficticio). Si coincide, la orden queda pendiente; si cambian un carácter, queda bloqueada. El contador solo ve sus órdenes y el dueño ve todas las de la empresa.

**Pendiente:** operación real de Tangem, API y base de datos, y prueba en Safari de iPhone (hasta ahora solo con emulación).

## Plan de arranque

1. Abre la carpeta del proyecto en VS Code y revisa [AGENTS.md](AGENTS.md) y [SPEC-001-mvp.md](SPEC-001-mvp.md).
2. Abre Claude Code en modo Plan y comparte el [prompt maestro](PROMPT-MAESTRO-Boveda-PyME.md).
3. Envía el plan de Klaus al compañero revisor. Con el visto bueno, compartan un primer commit y trabajen en tres ramas.

| Responsable | Frente | Rama sugerida |
| --- | --- | --- |
| Miguel | Interfaz, landing y pruebas en iPhone | `feat/web` |
| Persona 2 | PostgreSQL, API, permisos e historial | `feat/api-ordenes` |
| Persona 3 | Tangem, integración y entrega | `feat/tangem` |

## Dos recorridos para evaluar

1. Crear una orden de prueba para un proveedor con destino conocido. Revisar importe y destino. Pasar a revisión en Tangem si la operación y el entorno están autorizados. La demo termina antes de firmar o mover fondos.
2. Crear otra orden con el mismo proveedor e importe y un destino distinto. Ver la comparación, el motivo del bloqueo y la decisión guardada. Volver a abrir la orden y comprobar que la decisión sigue visible.

Usen datos ficticios. Ante un fallo de Tangem, la orden queda pendiente de revisión. Si la integración no está disponible en la entrega, mostrar «Tangem pendiente de conexión» y describir qué parte está funcionando.

## Confirmaciones del evento

Antes de implementar, confirmen con el equipo organizador qué operación del MCP cuenta, cuál es el entorno autorizado y cómo podrán repetir la prueba quienes evalúen. Tengan lista una persona con acceso a la entrega oficial de Kaggle. En el formato que se indique, incluyan instrucciones para abrir la app, los dos recorridos y evidencia de la operación real del MCP.

- [Guía oficial de Tangem MCP](https://tangem.com/en/help-center/dapps-ai-agents/ai-agents/)
- [Configuración de repositorios en Devin](https://docs.devin.ai/es/onboard-devin/repo-setup)
- [Guía de entregas en Kaggle](https://www.kaggle.com/docs/competitions)

## Entrega: abrir y recorrer la demo

**Versión de entrega:** `703e22c` (rama `feat/rediseno-final`, PR #4). **Modo:** demostración con datos ficticios en un mock en memoria; la revisión es una simulación rotulada y la demo se detiene antes de firmar o enviar fondos. El backend de Julio (`feat/backend-rest`) y Tangem real son integraciones pendientes de esta versión.

**Opción 1, sin instalar nada:** https://julio-cuellar.github.io/hack-devfest/ (HTTPS, funciona en el teléfono). Publica el build de `703e22c` (`DEPLOY.txt` en esa URL lo confirma). Se puede instalar como app: iPhone, Safari → Compartir → «Añadir a pantalla de inicio»; Android, Chrome → «Instalar». La instalación aún no se ha probado en teléfonos físicos (ver `design-handoff/entrega/ENTREGA.md`, sección 6).

**Opción 2, en local (la versión exacta):**

```sh
git clone https://github.com/Julio-Cuellar/hack-devfest
cd hack-devfest
git switch feat/rediseno-final        # debe estar en 703e22c o posterior
npm ci
npm run dev
```

1. Abran la dirección que imprime la terminal (por defecto `http://localhost:5173`).
2. Pulsen **Abrir Bóveda**, elijan **Dueño** y escriban el código `demo`.
3. **Orden A (bloqueada):** «Ver motivo». Se ve el motivo, los dos destinos y el carácter distinto subrayado; no hay botón de revisión.
4. **Orden B (pendiente):** «Revisar» y luego «Solicitar revisión». Debe leerse «Revisión solicitada (simulación)»; un doble clic deja un solo intento en el historial.

Los datos se reinician al recargar la página. Capturas, video y evidencia de la prueba: `design-handoff/entrega/captura/` (`recorrido.mp4`, PNG de escritorio y de móvil 390 px, `verificacion.json`) y paquete de Kaggle en `design-handoff/entrega/ENTREGA.md` (PR #5).
