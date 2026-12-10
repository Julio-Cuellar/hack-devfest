'use strict';
/**
 * Genera boveda-advisor.workflow.json (importable en n8n 2.x).
 *
 *   node advisor/n8n/construir-workflow.js            # escribe boveda-advisor.workflow.json
 *   NODOS_DIR=/ruta/a/nodos node construir-workflow.js
 *
 * Los nodos Code se leen tal cual de NODOS_DIR/webhook (por defecto advisor/n8n/nodos, generados por
 * advisor/scripts/empaquetar.js): no se editan a mano; ellos ya llevan los prompts. No se escribe ningun secreto en el JSON: los nodos solo
 * referencian credenciales por id.
 */
const fs = require('node:fs');
const path = require('node:path');

const AQUI = __dirname;
const NODOS_DIR = path.resolve(process.env.NODOS_DIR || path.join(AQUI, 'nodos'));
const SALIDA = path.resolve(process.env.SALIDA || path.join(AQUI, 'boveda-advisor.workflow.json'));

const CRED_WEBHOOK = { id: 'BovedaWebhookAuth01', name: 'Boveda webhook (X-Boveda-Secret)' };
const CRED_ANTHROPIC = { id: 'BovedaAnthropic0001', name: 'Anthropic (Boveda)' };
const CRED_BANXICO = { id: 'BovedaBanxico00001', name: 'Banxico (Boveda)' };
// CON_BANXICO=1 anade la consulta de CETES (nodo "Leer CETES" + credencial "Banxico (Boveda)").
// Por defecto va apagada: sin token de Banxico el servicio Node tampoco consulta y usa el respaldo.
const CON_BANXICO = process.env.CON_BANXICO === '1';
const MODELO = 'claude-haiku-5-5'; // mismo valor por defecto que advisor/src/app.js (ADVISOR_MODEL)
const WORKFLOW_ID = 'BovedaAdvisor0001';


const nodos = [];
const conexiones = {};
let y = 0;
function nodo(nombre, tipo, version, parametros, pos, extra = {}) {
  const n = { parameters: parametros, id: 'n-' + String(nodos.length + 1).padStart(2, '0'), name: nombre, type: tipo, typeVersion: version, position: pos, ...extra };
  nodos.push(n);
  return n;
}
// conectar('A', 'B') o conectar('A', 'B', salida)
function conectar(de, a, salida = 0) {
  conexiones[de] = conexiones[de] || { main: [] };
  while (conexiones[de].main.length <= salida) conexiones[de].main.push([]);
  conexiones[de].main[salida].push({ node: a, type: 'main', index: 0 });
}

// ---------------- credenciales y bloques comunes ----------------
const authWebhook = { authentication: 'headerAuth' };
const credWebhook = { httpHeaderAuth: CRED_WEBHOOK };
const credAnthropic = { anthropicApi: CRED_ANTHROPIC };
const credBanxico = { httpHeaderAuth: CRED_BANXICO };

function responder(nombre, pos, codigo = '={{ $json.status }}', cuerpo = '={{ JSON.stringify($json.body) }}') {
  return nodo(nombre, 'n8n-nodes-base.respondToWebhook', 1.5, {
    respondWith: 'text',
    responseBody: cuerpo,
    options: { responseCode: codigo, responseHeaders: { entries: [{ name: 'Content-Type', value: 'application/json; charset=utf-8' }] } },
  }, pos);
}

// ---------------- health ----------------
function armarHealth() {
  nodo('Webhook health', 'n8n-nodes-base.webhook', 2.1, {
    httpMethod: 'GET', path: 'boveda-advisor-health', ...authWebhook, responseMode: 'responseNode', options: {},
  }, [0, 600], { webhookId: 'boveda-advisor-health-0001', credentials: credWebhook });
  nodo('Probar Anthropic', 'n8n-nodes-base.httpRequest', 4.2, {
    method: 'GET', url: 'https://api.anthropic.com/v1/models?limit=1',
    authentication: 'predefinedCredentialType', nodeCredentialType: 'anthropicApi',
    sendHeaders: true, headerParameters: { parameters: [{ name: 'anthropic-version', value: '2023-06-01' }] },
    options: { timeout: 8000 },
  }, [260, 600], { credentials: credAnthropic, onError: 'continueRegularOutput' });
  nodo('Armar health', 'n8n-nodes-base.code', 2, {
    mode: 'runOnceForAllItems', language: 'javaScript',
    jsCode: [
      "const r = $input.first().json;",
      "// llm=true solo si la credencial de Anthropic respondio bien (lista de modelos).",
      "const llm = !!r && !r.error && Array.isArray(r.data);",
      "return [{ json: { status: 200, body: { ok: true, llm } } }];",
    ].join('\n'),
  }, [520, 600]);
  responder('Responder health', [780, 600]);
  conectar('Webhook health', 'Probar Anthropic');
  conectar('Probar Anthropic', 'Armar health');
  conectar('Armar health', 'Responder health');
}


// ---------------- principal: POST boveda-advisor ----------------
const CARPETA_NODOS = path.join(NODOS_DIR, 'webhook');
function codigo(nombreArchivo) {
  const f = path.join(CARPETA_NODOS, nombreArchivo);
  if (!fs.existsSync(f)) throw new Error('Falta ' + f + ' (genera los nodos con advisor/scripts/empaquetar.js o ajusta NODOS_DIR)');
  return fs.readFileSync(f, 'utf8');
}
function code(nombre, archivo, pos) {
  return nodo(nombre, 'n8n-nodes-base.code', 2, { mode: 'runOnceForAllItems', language: 'javaScript', jsCode: codigo(archivo) }, pos);
}
let _idIf = 0;
function si(nombre, expresion, pos) {
  _idIf += 1;
  return nodo(nombre, 'n8n-nodes-base.if', 2.2, {
    conditions: {
      options: { caseSensitive: true, leftValue: '', typeValidation: 'loose', version: 2 },
      conditions: [{ id: 'cond-' + _idIf, leftValue: expresion, rightValue: '', operator: { type: 'boolean', operation: 'true', singleValue: true } }],
      combinator: 'and',
    },
    options: {},
  }, pos);
}
// Llamada a Anthropic: la clave solo vive en la credencial (anthropicApi). Reintenta 1 vez y, si falla,
// sigue con la salida normal (el nodo Code siguiente degrada a respuesta controlada).
function llamadaAnthropic(nombre, origen, pos) {
  return nodo(nombre, 'n8n-nodes-base.httpRequest', 4.2, {
    method: 'POST', url: 'https://api.anthropic.com/v1/messages',
    authentication: 'predefinedCredentialType', nodeCredentialType: 'anthropicApi',
    sendHeaders: true, headerParameters: { parameters: [{ name: 'anthropic-version', value: '2023-06-01' }] },
    sendBody: true, contentType: 'json', specifyBody: 'json',
    jsonBody: "={{ JSON.stringify($('" + origen + "').first().json.requestBody) }}",
    options: { timeout: 20000 },
  }, pos, { credentials: credAnthropic, onError: 'continueRegularOutput', retryOnFail: true, maxTries: 2, waitBetweenTries: 1000 });
}

function armarPrincipal() {
  nodo('Webhook', 'n8n-nodes-base.webhook', 2.1, {
    httpMethod: 'POST', path: 'boveda-advisor', ...authWebhook, responseMode: 'responseNode', options: {},
  }, [0, 0], { webhookId: 'boveda-advisor-post-0001', credentials: credWebhook });
  code('Validar', 'validar.js', [240, 0]);
  si('¿Solicitud válida?', '={{ $json.ok }}', [480, 0]);
  code('Preparar extracción', 'preparar-extraccion.js', [720, -80]);
  si('¿Extraer con LLM?', '={{ $json.usarLLM }}', [960, -80]);
  llamadaAnthropic('Extraer (LLM)', 'Preparar extracción', [1200, -160]);
  code('Leer extracción', 'leer-extraccion.js', [1440, -80]);
  if (CON_BANXICO) {
  si('¿Consultar CETES?', '={{ $json.consultarCetes }}', [1680, -80]);
  nodo('Leer CETES', 'n8n-nodes-base.httpRequest', 4.2, {
    method: 'GET', url: 'https://www.banxico.org.mx/SieAPIRest/service/v1/series/SF282/datos/oportuno',
    authentication: 'genericCredentialType', genericAuthType: 'httpHeaderAuth',
    options: { timeout: 5000 },
  }, [1920, -160], { credentials: credBanxico, onError: 'continueRegularOutput' });
  }
  code('Procesar', 'procesar.js', [2160, -80]);
  si('¿Redactar con LLM?', '={{ $json.redactarConLLM }}', [2400, -80]);
  code('Preparar redacción', 'preparar-redaccion.js', [2640, -160]);
  llamadaAnthropic('Redactar (LLM)', 'Preparar redacción', [2880, -160]);
  code('Elegir respuesta', 'elegir-respuesta.js', [3120, -160]);
  code('Armar respuesta', 'armar-respuesta.js', [3360, -80]);
  responder('Responder', [3600, 0]);

  conectar('Webhook', 'Validar');
  conectar('Validar', '¿Solicitud válida?');
  conectar('¿Solicitud válida?', 'Preparar extracción', 0);
  conectar('¿Solicitud válida?', 'Responder', 1);
  conectar('Preparar extracción', '¿Extraer con LLM?');
  conectar('¿Extraer con LLM?', 'Extraer (LLM)', 0);
  conectar('¿Extraer con LLM?', 'Leer extracción', 1);
  conectar('Extraer (LLM)', 'Leer extracción');
  if (CON_BANXICO) {
    conectar('Leer extracción', '¿Consultar CETES?');
    conectar('¿Consultar CETES?', 'Leer CETES', 0);
    conectar('¿Consultar CETES?', 'Procesar', 1);
    conectar('Leer CETES', 'Procesar');
  } else {
    conectar('Leer extracción', 'Procesar');
  }
  conectar('Procesar', '¿Redactar con LLM?');
  conectar('¿Redactar con LLM?', 'Preparar redacción', 0);
  conectar('¿Redactar con LLM?', 'Armar respuesta', 1);
  conectar('Preparar redacción', 'Redactar (LLM)');
  conectar('Redactar (LLM)', 'Elegir respuesta');
  conectar('Elegir respuesta', 'Armar respuesta');
  conectar('Armar respuesta', 'Responder');
}

module.exports = { nodo, conectar, nodos, conexiones, responder, MODELO, credAnthropic, credWebhook, authWebhook, NODOS_DIR, SALIDA, WORKFLOW_ID, armarHealth, armarPrincipal };

if (require.main === module) {
  armarPrincipal();
  armarHealth();
  const wf = {
    id: WORKFLOW_ID, name: 'Boveda asesor', active: false, nodes: nodos, connections: conexiones,
    settings: { executionOrder: 'v1', saveDataErrorExecution: 'none', saveDataSuccessExecution: 'none', saveManualExecutions: false, saveExecutionProgress: false, executionTimeout: 120 },
    pinData: {}, tags: [],
  };
  fs.writeFileSync(SALIDA, JSON.stringify(wf, null, 2) + '\n');
  console.log('escrito', SALIDA, nodos.length + ' nodos');
}
