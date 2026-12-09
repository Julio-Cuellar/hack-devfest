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
2. Pulsen **Abrir Bóveda**, elijan un rol y escriban el código de acceso del mock: `demo`. El selector de rol está marcado «Demo» y no es un control de seguridad.
3. La bandeja trae dos órdenes del mismo proveedor, importe, activo y red. Solo cambia el destino solicitado.

**Orden A, destino alterado.** Con cualquier rol, abran «Ver detalle» en la orden **Bloqueada**. Debe verse el motivo del bloqueo, ambos destinos completos con el carácter distinto subrayado («1 de 40 caracteres no coinciden») y ninguna acción de revisión ni de rechazo.

**Orden B, destino coincidente.** Entren como **Dueño**, abran la orden **Pendiente** y pulsen «Solicitar revisión». Por defecto la demostración responde con la simulación rotulada. Para probar otros resultados, antes de pulsar abran «Controles de la demostración» (enlace del pie de página, solo en modo demo) y elijan:

| Resultado del mock | Qué debe verse |
| --- | --- |
| Tangem pendiente de conexión | Aviso «Tangem pendiente de conexión»; la orden sigue pendiente. |
| Revisión solicitada (simulación) (por defecto) | Distintivo, aviso y evento del historial rotulados como simulación; no es confirmación de Tangem. |
| Fallo confirmado | La orden vuelve a pendiente y se puede reintentar. |
| Resultado incierto | «Sin confirmar»; no se habilita otro intento. |

Un doble clic en «Solicitar revisión» deja un solo «Solicitud de revisión iniciada» en el historial.

**Capturar órdenes nuevas.** Como **Contador**, en «Nueva orden», el destino registrado del proveedor de ejemplo es `0x5aAeb6053F3E94C9b9A09f33669435E7Ef1BeAed` (ficticio). Si coincide, la orden queda pendiente; si cambian un carácter, queda bloqueada. El contador solo ve sus órdenes y el dueño ve todas las de la empresa.

**Modos de datos.** `npm run dev` y `npm run build` usan la demostración (mock). Con `VITE_DATA_MODE=api` la app no inventa datos: comprueba `/api/session` y, si el servidor no responde, muestra «Servicio no disponible». Las rutas del equipo 1 aún no están publicadas, así que en ese modo todavía no hay bandeja real.

## App instalable (PWA)

Misma interfaz en escritorio y móvil. Instalar exige HTTPS (o `localhost`). Con la URL estable del despliegue: **Android (Chrome)** → botón «Instalar» de la portada o menú ⋮ → «Instalar app»; **iPhone (Safari)** → Compartir → «Añadir a pantalla de inicio». Al mantener pulsado el icono aparece el acceso directo «Abrir Bóveda». Lista de comprobación para el dispositivo físico: el icono muestra el anillo con punto dorado; abre sin barra del navegador; arranca en la bandeja (o en el acceso si no hay sesión); sin conexión abre la interfaz y los datos muestran su error.

**Pendiente:** operación real de Tangem, API y base de datos, URL HTTPS estable (y el QR que apunte a ella) y prueba en iPhone y Android físicos (hasta ahora solo con emulación).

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
