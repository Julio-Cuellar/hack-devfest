'use strict';

/**
 * Mini ejecutor de n8n para las pruebas (sin red, sin n8n).
 *
 * correrNodo() corre el código generado de un nodo Code como lo haría n8n: dentro de una función
 * asíncrona, SIN require, module, process ni Buffer, con `$input`, `$()` y `console` simulados.
 *
 * ejecutarCadena() recorre el workflow descrito en n8n/nodos/README.md con los mismos nodos Code
 * generados; los nodos IF y HTTP Request se emulan aquí. El LLM y CETES son funciones simuladas.
 */

const vm = require('node:vm');
const { construirWebhook } = require('../scripts/empaquetar');

const FECHA_FIJA = '2026-12-09';

function fechaFija(iso) {
  return class FechaFija extends Date {
    constructor(...args) {
      if (args.length) super(...args);
      else super(`${iso}T12:00:00.000Z`);
    }
    static now() { return new Date(`${iso}T12:00:00.000Z`).getTime(); }
  };
}

/**
 * @param {string} codigo   contenido de un archivo de n8n/nodos/webhook
 * @param {object} contexto { entrada, nodos, fecha, logs, env }
 *   entrada: json del ítem de entrada ($input) o undefined si no hay ítems
 *   nodos:   { 'Nombre': { ejecutado:boolean, json } } lo que ven $('Nombre')
 *   logs:    arreglo donde se recoge console.log
 *   env:     valor de $env (si es una función, se invoca al leer $env para simular que n8n lo bloquea)
 */
async function correrNodo(codigo, { entrada, nodos = {}, fecha = FECHA_FIJA, logs = [], env } = {}) {
  const sandbox = {
    $input: {
      first: () => (entrada === undefined ? undefined : { json: entrada }),
      all: () => (entrada === undefined ? [] : [{ json: entrada }]),
    },
    $: (nombre) => {
      const n = nodos[nombre];
      if (!n) throw new Error(`Nodo inexistente en la simulación: ${nombre}`);
      return {
        isExecuted: n.ejecutado !== false,
        first: () => {
          if (n.ejecutado === false) throw new Error(`El nodo ${nombre} no se ejecutó`);
          return { json: n.json };
        },
      };
    },
    console: { log: (...a) => logs.push(a.join(' ')) },
    Date: fechaFija(fecha),
  };
  if (typeof env === 'function') Object.defineProperty(sandbox, '$env', { get: env });
  else if (env !== undefined) sandbox.$env = env;
  const contextoVm = vm.createContext(sandbox);
  const resultado = await vm.runInContext(`(async () => {\n${codigo}\n})()`, contextoVm);
  return JSON.parse(JSON.stringify(resultado));
}

const NODOS = {
  Validar: 'validar.js',
  'Preparar extracción': 'preparar-extraccion.js',
  'Leer extracción': 'leer-extraccion.js',
  Procesar: 'procesar.js',
  'Preparar redacción': 'preparar-redaccion.js',
  'Elegir respuesta': 'elegir-respuesta.js',
  'Armar respuesta': 'armar-respuesta.js',
};

/** Respuesta que un HTTP Request con «On Error: Continue» entrega cuando la llamada falla. */
const ERROR_HTTP = { error: { message: 'fallo simulado del HTTP Request', httpCode: '500' } };

async function http(simulado, cuerpo, etapa) {
  try {
    const r = await simulado(cuerpo, etapa);
    if (r === undefined) return ERROR_HTTP;
    // { __http: { status } } = el proveedor contestó con ese estado (el HTTP Request con On Error: Continue lo entrega como error).
    if (r && r.__http) return { error: { message: `Estado HTTP ${r.__http.status}`, httpCode: String(r.__http.status) } };
    return JSON.parse(JSON.stringify(r));
  } catch {
    return ERROR_HTTP;
  }
}

/**
 * @param {object}   p
 * @param {*}        p.body     cuerpo del webhook
 * @param {Function} [p.llm]    (requestBody, etapa) => respuesta de Anthropic (lanzar = fallo del HTTP)
 * @param {Function} [p.cetes]  si existe, el workflow tiene el nodo HTTP «Leer CETES»: () => respuesta
 * @param {string}   [p.fecha]
 * @param {object}   [p.codigos] código de los nodos (por defecto, el recién generado)
 * @returns {{status:number, body:object, logs:string[], ejecutados:string[], peticiones:object[]}}
 */
async function ejecutarCadena({ body, llm, cetes, fecha = FECHA_FIJA, codigos = construirWebhook() }) {
  const nodos = {};
  const logs = [];
  const ejecutados = [];
  const peticiones = [];
  const correr = async (nombre, entrada) => {
    const json = (await correrNodo(codigos[NODOS[nombre]], { entrada, nodos, fecha, logs }))[0].json;
    nodos[nombre] = { ejecutado: true, json };
    ejecutados.push(nombre);
    return json;
  };
  const noEjecutado = (nombre) => { nodos[nombre] = { ejecutado: false, json: null }; };
  const fin = (json) => ({ status: json.status, body: json.body, logs, ejecutados, peticiones });
  const simularLLM = llm || (async () => { throw new Error('sin LLM simulado'); });

  nodos.Webhook = { ejecutado: true, json: { headers: {}, params: {}, query: {}, body } };
  for (const n of ['Preparar extracción', 'Leer extracción', 'Procesar', 'Preparar redacción', 'Elegir respuesta', 'Armar respuesta', 'Leer CETES']) {
    noEjecutado(n);
  }

  const validado = await correr('Validar', nodos.Webhook.json);
  if (!validado.ok) return fin(validado);

  const previo = await correr('Preparar extracción', validado);
  let entradaLeer = previo;
  if (previo.usarLLM) {
    peticiones.push({ etapa: 'extraccion', requestBody: previo.requestBody });
    entradaLeer = await http(simularLLM, previo.requestBody, 'extraccion');
  }
  const leido = await correr('Leer extracción', entradaLeer);

  let entradaProcesar = leido;
  if (leido.consultarCetes && cetes) {
    entradaProcesar = await http(cetes, null, 'cetes');
    nodos['Leer CETES'] = { ejecutado: true, json: entradaProcesar };
    ejecutados.push('Leer CETES');
  }
  const procesado = await correr('Procesar', entradaProcesar);

  let entradaArmar = procesado;
  if (procesado.redactarConLLM) {
    const prep = await correr('Preparar redacción', procesado);
    peticiones.push({ etapa: 'redaccion', requestBody: prep.requestBody });
    const respuestaRedaccion = await http(simularLLM, prep.requestBody, 'redaccion');
    entradaArmar = await correr('Elegir respuesta', respuestaRedaccion);
  }
  return fin(await correr('Armar respuesta', entradaArmar));
}

module.exports = { correrNodo, ejecutarCadena, NODOS, ERROR_HTTP, FECHA_FIJA };
