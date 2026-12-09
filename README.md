# hack-devfest

## Bóveda PyME

Base local para el DevFest. El objetivo del equipo es construir una bandeja para capturar, revisar y conservar decisiones sobre órdenes de pago a proveedores. Esta plantilla incluye el entorno web y una pantalla inicial.

## Iniciar

Usen Node.js 22.12 o posterior y npm desde la carpeta del proyecto. La base también admite Node.js 20 a partir de 20.19. Se comprobó con Node.js 24.

```sh
npm ci
npm run dev
```

Abran la URL que indique Vite. Para verificar TypeScript y compilar, ejecuten `npm run build`.

Si el repositorio del equipo ya tiene una app, partan de la app existente. Si está vacío, una sola persona incorpora esta base y comparte el primer commit. Cada integrante crea su rama desde ese commit.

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
