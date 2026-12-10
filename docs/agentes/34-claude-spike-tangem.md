# Claude 2: prueba aislada de viabilidad de Tangem MCP

Trabajas **solo** en el worktree `.worktrees/spike-tangem` (rama `spike/tangem-mcp`, fuera de la rama de entrega; no se integra). Lee `30-reglas-comunes-multiempresa.md`, `SPEC-001-mvp.md` (sección Tangem), `AGENTS.md` y `backend/.../tangem/TangemGateway.java`. Hecho el PDF del taller (`~/Descargas/DESIGNED—tangem-mcp-workshop-full-deck-v2.pdf`, léelo tú también) y el portal `https://mcp.tangem.org/`, **la documentación pública de las herramientas no está**: no inventes nada.

## Lo que ya se sabe (del PDF; verifícalo, no lo des por cierto)
- Endpoint `https://mcp.tangem.org/mcp`, HTTP remoto con OAuth; se vincula escaneando un QR con la app Tangem ≥ 6.8 y eligiendo **una** wallet. Redes con saldo: Bitcoin y 11 EVM. **No menciona testnet ni sandbox**; el taller reparte ETH real.
- 14 herramientas: 12 de lectura y 2 que crean una solicitud que se firma (`transactions__send_transaction`, `express__exchange_intent_create`). Siempre se llama primero `wallets__get_tokens`.
- Envío: `send_transaction` devuelve `intentId` y `deeplink`. `get_transaction_status`: `CREATED` = no firmada **o rechazada**; `COMPLETED` = firmada, con `txHash`. Se consulta **una vez, cuando el usuario dice «ya firmé»**.
- Beta; sin límites de transacción, sin campo «motivo», sin llamadas a contratos.

## Qué haces (sin credenciales, sin wallet, sin enviar nada)
1. **Documento** `docs/spikes/tangem-mcp-viabilidad.md` con: lo confirmado y lo no confirmado, qué acceso falta (conectar la wallet, vigencia y alcance del OAuth, uso sin persona presente, si existe testnet), y viabilidad para la 2.0 con su condición.
2. **Runbook** para que la persona del equipo conecte una wallet de prueba y ejecute solo lecturas (`wallets__get_tokens`, `transactions__get_balances`) desde Claude Code (`claude mcp add --transport http -s local tangem https://mcp.tangem.org/mcp`), con la tabla de decisión: si **no** aparece una red de prueba, la transferencia queda como **simulación explícita** y no se llama `send_transaction`.
3. **Adaptador** `RealTangemGateway` (tras `TANGEM_MODE=real`) con un cliente MCP mínimo sobre `java.net.http.HttpClient` (JSON-RPC por HTTP; sin SDK ni dependencias nuevas): `initialize`, `tools/call`. Mapea: `send_transaction` correcto → `Confirmed(intentId)`; respuesta `isError` → `Failed`; tiempo agotado tras enviar o respuesta ilegible → `Uncertain`. Estados de consulta: `CREATED` → `PENDING_APPROVAL` (texto: «Sin firmar o rechazada»; nunca afirmes «rechazada»), `COMPLETED` → `CONFIRMED` con `txHash`. La solicitud se arma **solo** con los datos guardados de la orden (red, activo, monto, destino) y la dirección de origen de `get_tokens`, nunca con datos del cliente.
4. **Pruebas contra un servidor MCP falso** (`com.sun.net.httpserver.HttpServer` en un puerto local, que **sí** puede abrirse con tu herramienta de Bash fuera del sandbox de Luna; no uses la red real): éxito, `isError`, timeout, respuesta rota, `CREATED`, `COMPLETED`, y que una orden bloqueada **jamás** llega al cliente MCP.
5. **Propuesta de integración** en el mismo documento: un estado nuevo `confirmed` con `txHash` en `OrderStatus`, el botón «Ya firmé», abrir el `deeplink` desde la app móvil, y dónde se guardan los tokens OAuth por organización (en servidor, cifrados). Como propuesta; no la implementes fuera de tu rama.

## Límites
Puedes leer páginas públicas (portal y metadatos de descubrimiento OAuth `/.well-known/...`) sin enviar credenciales. **No** crees cuentas, **no** intentes autenticarte, **no** llames a `send_transaction` ni a ninguna herramienta real, **no** guardes tokens. Informe de la regla 10 con lo que **no** pudiste verificar.
