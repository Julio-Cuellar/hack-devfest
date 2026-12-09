# Evidencia: uso real de Tangem MCP

Fecha: 9 de diciembre de 2026, 16:57 (hora de Ciudad de México).

## Conexión

- Servidor: `https://mcp.tangem.org/mcp` (oficial de Tangem).
- Cliente: Claude, como conector personalizado de la cuenta del equipo.
- Vinculación: QR escaneado con la app de Tangem; el dueño aprobó una sola wallet.
- Permisos usados: solo lectura. No se llamó a `send_transaction` ni a ninguna herramienta de intercambio.

## Llamada realizada

| Herramienta | Resultado |
|---|---|
| `wallets__get_tokens` | Respuesta correcta. Wallet aprobada `B512EB0B…DACC7D` con 2 activos: Bitcoin (`bitcoin`) y Ethereum (`ethereum`) |

La app de Tangem aún no comparte las direcciones de esos activos con el agente (`addresses: []`). Por eso no se leyeron saldos: según la propia herramienta, sin direcciones no se puede consultar ni enviar.

## Cómo se relaciona con la app

- La revisión de Bóveda PyME sigue **emulada** (`TANGEM_MODE=simulated`) y se rotula «Simulación», como aceptó el staff del evento.
- La conexión con Tangem es real y se demuestra con esta lectura desde el MCP oficial.
- Una orden bloqueada nunca llega a Tangem: el bloqueo ocurre en el servidor antes de cualquier llamada.
- No se firmó ni envió ninguna transacción.

## Para repetirla

1. Agregar el conector `https://mcp.tangem.org/mcp` en Claude y vincular la wallet con la app de Tangem 6.8 o posterior.
2. Pedir al agente: «Lista los tokens de mi wallet de Tangem».
3. Revocar el acceso después: Settings → Connections → Connected Agents en la app de Tangem.
