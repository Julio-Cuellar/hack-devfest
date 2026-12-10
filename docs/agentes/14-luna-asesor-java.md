# LU4 — Asesor en el backend (puerta Spring hacia el servicio Node)

Lee primero `docs/agentes/10-reglas-comunes-ola.md` y la sección 2 de `docs/integracion/contrato-proveedores-asesor.md`. Trabajas en tu worktree y tu rama; no hagas push ni merge.

## Alcance
Eres dueño del paquete nuevo `mx.boveda.backend.advisor`, de sus pruebas y de una sección «Asesor de créditos» en `backend/README.md` (solo añades esa sección: variables `ADVISOR_MODE`, `ADVISOR_URL`, `ADVISOR_MAX_IMAGE_BYTES`, `ADVISOR_TIMEOUT`, cómo arrancar el servicio de `advisor/`, privacidad). `application.yml` ya tiene las propiedades `boveda.advisor.mode|url|max-image-bytes|timeout` (congelado). No toques `advisor/` (raíz del repo; es de LU3), proveedores ni órdenes.
Sigue el patrón de `tangem/TangemConfiguration.java`, `TangemGateway` y `TangemController`.

## Entregables
1. `AdvisorGateway` (interfaz): `AdvisorStatus status()` y `AdvisorReply advise(AdvisorRequest request)`.
2. `UnavailableAdvisorGateway` (modo `unavailable`, por defecto): `status()` = `not_connected`, `llm=false`, label «Asesor pendiente de conexión»; `advise` lanza `ApiException` `503 advisor_not_connected` («Asesor pendiente de conexión»).
3. `LocalAdvisorGateway` (modo `local`): usa `RestClient` o `java.net.http.HttpClient` hacia `boveda.advisor.url`: `GET /health` para el estado (`connected` si responde `ok`; `llm` según el campo; label «Asesor conectado» o «Asesor sin modelo de IA: solo formulario guiado»; si no responde, `not_connected`/«Asesor pendiente de conexión», sin lanzar) y `POST /advise` para consultar, con el tiempo máximo `boveda.advisor.timeout`. Fallos de red, tiempo agotado o `5xx` → `503 advisor_not_connected`; `400` del servicio con `{error:{code:validation_failed, fields}}` → `422 validation_failed` con los mismos `fields`. Nunca incluyas el cuerpo enviado en ninguna excepción ni mensaje.
4. `AdvisorConfiguration`: elige el bean con `boveda.advisor.mode` (`unavailable` | `local`); cualquier otro valor falla al arrancar con mensaje claro («Modo de asesor desconocido: …»), como Tangem.
5. `AdvisorController`: `GET /api/advisor/status` y `POST /api/advisor/messages`, cualquier rol autenticado (no uses `@PreAuthorize` por rol; `/api/**` ya exige autenticación). El cuerpo y la respuesta son los del contrato. Validación **antes** de llamar al servicio, errores `422 validation_failed` con `fields` (lista `{field, message}`), todos a la vez: debe venir al menos una entrada útil (`messages` con texto, `image` o `form`); `messages` hasta 10, cada `text` hasta 2000 caracteres; `image.mediaType` en `image/jpeg`, `image/png`, `image/webp`; `image.dataBase64` base64 válido y de hasta `max-image-bytes` decodificados (comprueba la longitud antes de decodificar para no asignar memoria de más); `form.kind` en `tienda|prestamo|cobranza` y, según el tipo, importes con `OrderRules.DECIMAL`, enteros positivos y booleanos. Mensajes en español y con nombres de campo del contrato (`messages`, `image`, `form.cashPrice`, …).
6. Privacidad: el paquete **no persiste nada** (sin repositorios ni entidades), **no registra** cuerpos ni respuestas y los mensajes de error no los incluyen. Añade una prueba que capture la salida de la aplicación (`OutputCaptureExtension`) durante una consulta con un texto y un base64 reconocibles y compruebe que no aparecen en ella.

## Pruebas obligatorias (primero RED)
- `AdvisorControllerTest` (`@IntegrationTest`, `@MockitoBean AdvisorGateway`): estado en ambos roles; sin token `401`; `messages` válidos devuelven la respuesta del gateway tal cual; cada regla de validación del entregable 5 con su campo; `form` válido de cada tipo; imagen de más de `max-image-bytes` → `422 image`; `ApiException 503` del gateway llega como `503 advisor_not_connected` con el formato único.
- `UnavailableAdvisorGatewayTest` y arranque en modo `unavailable` sin servicio: estado `not_connected` y `503` al consultar.
- `LocalAdvisorGatewayTest` contra un servidor HTTP falso levantado en la prueba (`com.sun.net.httpserver.HttpServer` en un puerto libre): estado conectado con y sin `llm`; servidor caído; respuesta lenta que supera el tiempo máximo; `500`; `400` con `fields` → `422`; respuesta correcta con todos los campos; JSON roto → `503`.
- `AdvisorConfigurationTest`: modos `unavailable`, `local` y uno desconocido (falla al arrancar).
- Privacidad: ver entregable 6.
Cada clase limpia lo que use (no hay tablas propias). No dependas de Node ni de red.

## Validación
`cd backend && ./mvnw -q -B -o test` en verde (incluidas las pruebas ajenas) y cobertura de líneas ≥ 80 % del paquete `advisor`.
