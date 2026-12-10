# Nodos Code del asesor en n8n (variante webhook)

Reproducen `POST /advise` de `advisor/src/app.js`. Los archivos `webhook/*.js` están **generados** por `node scripts/empaquetar.js` a partir de módulos probados: no se editan a mano. Se pegan enteros en un nodo **Code** (lenguaje JavaScript, modo **Run Once for All Items**). Si cambias un módulo, regenera y vuelve a pegar. Una prueba (`npm test`) avisa si algo quedó desactualizado.

Los archivos `procesar.js` y `elegir-respuesta.js` de este mismo directorio son de la variante Telegram (`GUIA-N8N.md`): **no se usan** en el workflow del webhook.

## Qué hace cada pieza

Los nodos Code solo preparan e interpretan. Las llamadas a Anthropic (y a Banxico) son nodos **HTTP Request** del workflow.

Entrada del webhook: `POST /webhook/boveda-advisor` con el JSON de `AdvisorRequest` (`messages`, `image`, `form`; los `null` cuentan como ausentes). El nodo `Webhook` entrega `{headers, params, query, body}`.

Salida a devolver: `Respond to Webhook` con código `{{ $json.status }}` y cuerpo JSON `{{ $json.body }}`. Con estado 200 el cuerpo es `{action, text, semaphore, kind, warnings}`; con 400 es `{error:{code:'validation_failed', message, fields:[{field,message}]}}`.

## Nodos Code (nombres exactos)

Solo estos nombres son referenciados por código (`$('Nombre')`): `Validar`, `Preparar extracción`, `Leer extracción`, `Procesar`, `Elegir respuesta` y, opcional, `Leer CETES`. Los demás (IF, HTTP, Webhook, Responder) pueden llamarse como quieras; abajo van los nombres sugeridos.

| # | Nodo (nombre exacto) | Archivo | Lee | Devuelve (1 ítem) |
|---|---|---|---|---|
| 1 | `Validar` | `webhook/validar.js` | `$input.first().json.body` (el ítem del `Webhook`) | válido: `{ok:true, status:200, ruta:'formulario'\|'llm', solicitud}` (`solicitud` = cuerpo sin `null`s). Inválido: `{ok:false, status:400, body:{error:{code:'validation_failed', message:'Revisa los datos enviados.', fields:[{field,message}]}}}` |
| 2 | `Preparar extracción` | `webhook/preparar-extraccion.js` | `$('Validar').first().json.solicitud` | formulario: `{usarLLM:false, extraccion}` (se construye sin LLM). Texto o imagen: `{usarLLM:true, requestBody}` (cuerpo JSON de `POST https://api.anthropic.com/v1/messages`) |
| 3 | `Leer extracción` | `webhook/leer-extraccion.js` | `$('Preparar extracción').first().json`; si `usarLLM` es true, además `$input.first().json` (respuesta del HTTP de extracción) | listo: `{estado:'ok', extraccion, usoLLM:boolean, consultarCetes:boolean}` (`consultarCetes` solo si es etiqueta de tienda). Sin modelo o fallo: `{estado:'terminal', terminal:true, consultarCetes:false, status:200, body:{action:'clarify', text, semaphore:null, kind:'unknown', warnings:['llm_not_configured'\|'llm_error']}, log}` |
| 4 | `Procesar` | `webhook/procesar.js` | `$('Leer extracción').first().json`; opcional `$('Leer CETES')` (solo si se ejecutó) | terminal de la entrada: se reenvía tal cual (`terminal:true`, `redactarConLLM:false`). Si no: `{terminal:false, redactarConLLM:boolean (true solo con texto o imagen y accion 'redactar'), tipoExtraido, resultado}` con `resultado` = salida de `procesar()` (`accion`, `ctx`, `plantilla`, `texto`, `motivo`, `log`, `advertencias`). Una excepción interna da el terminal `llm_error` |
| 5 | `Preparar redacción` | `webhook/preparar-redaccion.js` | `$('Procesar').first().json.resultado.ctx` | `{requestBody}` (Anthropic: system de `prompt-redaccion.md`, usuario = `JSON.stringify(ctx)`) |
| 6 | `Elegir respuesta` | `webhook/elegir-respuesta.js` | `$input.first().json` (respuesta del HTTP de redacción) y `$('Procesar').first().json.resultado` | `{texto, origen:'llm'\|'plantilla', motivo, fallas, llmError:boolean}`. Si el HTTP falló o vino vacío: plantilla y `llmError:true` |
| 7 | `Armar respuesta` | `webhook/armar-respuesta.js` | `$('Procesar').first().json`; opcional `$('Elegir respuesta')` (solo si se ejecutó) | `{status:200, body:{action,text,semaphore,kind,warnings}, log}` (mismo `mapResult` de `app.js`). Escribe en consola solo `log` = `{fecha,tipo_entrada,semaforo,estado_sipres}` |

Modelo: `claude-haiku-5-5` por defecto; los nodos de preparación lo toman de `$env.ADVISOR_MODEL` si n8n permite leer variables de entorno. `max_tokens`: 1800 (extracción) y 1200 (redacción), igual que `app.js`.

## Conexiones (en este orden)

```
Webhook -> Validar -> ¿Solicitud válida?      (IF  {{ $json.ok }} es true)
   falso      -> Responder                    (Validar ya trae status 400 y body)
   verdadero  -> Preparar extracción -> ¿Extraer con LLM?   (IF  {{ $json.usarLLM }} es true)
        verdadero -> Extraer (LLM) -> Leer extracción
        falso     ------------------> Leer extracción       (formulario: sin LLM)
Leer extracción -> ¿Consultar CETES?          (IF  {{ $json.consultarCetes }} es true)
   verdadero -> Leer CETES -> Procesar
   falso     ---------------> Procesar
Procesar -> ¿Redactar con LLM?                (IF  {{ $json.redactarConLLM }} es true)
   verdadero -> Preparar redacción -> Redactar (LLM) -> Elegir respuesta -> Armar respuesta
   falso     -----------------------------------------------------------> Armar respuesta
Armar respuesta -> Responder
```

`Leer extracción`, `Procesar` y `Armar respuesta` reciben dos ramas; solo una se ejecuta por petición. Si no usas CETES (sin token de Banxico), conecta `Leer extracción` directo a `Procesar` y omite `¿Consultar CETES?` y `Leer CETES`: se usa el respaldo de CETES, igual que `app.js` sin `BANXICO_TOKEN`.

## Nodos HTTP Request que el workflow debe poner

Todos con **On Error: Continue (regular output)** y respuesta en JSON (no «Never Error» obligatorio: los dos casos se entienden). La clave de Anthropic va solo en la credencial, nunca en el cuerpo.

| Nodo sugerido | Método y URL | Cuerpo / credencial | Tiempo |
|---|---|---|---|
| `Extraer (LLM)` | `POST https://api.anthropic.com/v1/messages` | Encabezado `anthropic-version: 2023-06-01`; credencial con `x-api-key`; JSON body = `{{ $('Preparar extracción').first().json.requestBody }}` | 20 s |
| `Redactar (LLM)` | igual | JSON body = `{{ $('Preparar redacción').first().json.requestBody }}` | 20 s |
| `Leer CETES` (opcional) | `GET https://www.banxico.org.mx/SieAPIRest/service/v1/series/SF282/datos/oportuno` | Header Auth `Bmx-Token` (credencial) | 5 s |

`app.js` pide la serie `SF282` y `Procesar` renombra `SF282` a `SF43936`, que es lo que espera `banxico.js`. Si el HTTP trae directo `SF43936`, también funciona.

## Qué pasa sin clave o sin modelo

- **Formulario (`form`)**: no usa LLM ni redacción; responde completo sin clave (`Preparar extracción` -> `Leer extracción` -> `Procesar` -> `Armar respuesta`).
- **Texto o imagen sin clave válida** (la credencial está vacía o es `REEMPLAZAR`, así que Anthropic contesta 401/403, `authentication_error` o n8n dice que falta la credencial): `Leer extracción` devuelve el terminal «Para revisar una oferta, usa el formulario guiado...» con `warnings:['llm_not_configured']`, igual que `app.js` sin `ANTHROPIC_API_KEY`.
- **Cualquier otro fallo del LLM** (tiempo agotado, 5xx, respuesta vacía, JSON no válido): terminal «No pude revisar la información...» con `warnings:['llm_error']`, estado 200, sin detalles del proveedor.
- **Fallo de la redacción**: se responde la plantilla determinista y se añade `llm_error` a `warnings`. Si la redacción no pasa el verificador, se usa la plantilla sin advertencia.
- Ninguna rama lanza una excepción sin controlar: cada nodo captura y degrada.

## Privacidad

Nada se guarda: la configuración del workflow debe ser `EXECUTIONS_DATA_SAVE_*=none`. Los nodos no escriben texto, imagen ni respuesta del modelo en consola; `Armar respuesta` solo escribe `{fecha, tipo_entrada, semaforo, estado_sipres}`.

## Regenerar y comprobar

```
cd advisor
node scripts/empaquetar.js     # reescribe n8n/nodos/procesar.js, elegir-respuesta.js y n8n/nodos/webhook/*.js
npm test                       # incluye paridad con POST /advise y la prueba de archivos al día
```

Diferencia deliberada con `app.js`: la validación de imagen en base64 no usa la expresión regular de grupos de 4 de `app.js` (con imágenes de varios MiB agota la pila en Node 24 y `/advise` responde 500); el veredicto es el mismo para todo lo demás (hay una prueba de equivalencia).

La tabla SIPRES (`config/sipres-tabla.json`) y `config/config.js` se incrustan al generar `webhook/procesar.js`, igual que `app.js` los carga. Cambiar la tabla = editar esos archivos y regenerar.
