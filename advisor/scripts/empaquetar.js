'use strict';

/**
 * Genera los archivos que se pegan en los nodos Code de n8n.
 *
 *   node scripts/empaquetar.js
 *
 * escribe:
 *   n8n/nodos/procesar.js            nodo "Procesar" (todos los módulos + el orquestador)
 *   n8n/nodos/elegir-respuesta.js    nodo "Elegir respuesta" (solo respuesta.js)
 *   n8n/nodos/webhook/*.js           los siete nodos de la variante webhook (ver n8n/nodos/README.md)
 *
 * Cada módulo se envuelve en su propia función para que sus nombres internos no choquen, y se
 * entrega un `require` mínimo para que flujo/procesar.js funcione igual dentro y fuera de n8n.
 * Los archivos generados NO se editan a mano: se cambia el módulo y se vuelve a generar
 * (una prueba avisa si quedaron desactualizados).
 */

const fs = require('node:fs');
const path = require('node:path');

const RAIZ = path.resolve(__dirname, '..');
const SALIDA = path.join(RAIZ, 'n8n', 'nodos');
const SALIDA_WEBHOOK = path.join(SALIDA, 'webhook');

const MODULOS = [
  ['validar-extraccion', 'extraccion/validar-extraccion.js'],
  ['calculo', 'calculo/calculo.js'],
  ['semaforo', 'semaforo/semaforo.js'],
  ['respuesta', 'respuesta/respuesta.js'],
  ['banxico', 'banxico/banxico.js'],
  ['sipres', 'sipres/sipres.js'],
];

function leer(relativa) {
  return fs.readFileSync(path.join(RAIZ, relativa), 'utf8').replace(/\r\n/g, '\n').trimEnd();
}

function envolver(nombre, fuente, conRequire) {
  const clave = JSON.stringify(nombre);
  if (conRequire) {
    return `__modulos[${clave}] = ((require) => {\nconst module = { exports: {} };\n${fuente}\nreturn module.exports;\n})(__require);\n`;
  }
  return `__modulos[${clave}] = (() => {\nconst module = { exports: {} };\n${fuente}\nreturn module.exports;\n})();\n`;
}

const REQUIRE_MINIMO = [
  'const __require = (ruta) => {',
  "  const clave = String(ruta).split('/').pop().replace(/\\.js$/, '');",
  "  if (!(clave in __modulos)) throw new Error('Módulo no empaquetado: ' + ruta);",
  '  return __modulos[clave];',
  '};',
  '',
].join('\n');

function cabecera(titulo) {
  return [
    '// GENERADO por scripts/empaquetar.js. No lo edites aquí: cambia el módulo y vuelve a generar.',
    `// Nodo Code de n8n: ${titulo}. Modo "Run Once for All Items", lenguaje JavaScript.`,
    '',
    'const __modulos = {};',
    '',
  ].join('\n');
}

const PIE_PROCESAR = [
  '',
  '// ---------------------------------------------------------------------------',
  '// CONFIGURACIÓN DE ESTE FLUJO (la única parte que se edita a mano en n8n)',
  '// ---------------------------------------------------------------------------',
  '',
  '// Tabla de SIPRES capturada a mano al llegar. La fila de abajo es FICTICIA: reemplázala.',
  '// estado: "registrada" o "no_registrada_confirmada" (esta última exige 2 o más términos buscados).',
  'const TABLA_SIPRES = [',
  '  {',
  "    nombre_comercial: 'Marca de Ejemplo',",
  "    razon_social: 'Ejemplo Financiero SA de CV',",
  "    estado: 'registrada',",
  "    terminos_buscados: ['Marca de Ejemplo', 'Ejemplo Financiero'],",
  "    fecha_consulta: '30/10/2026',",
  '    alerta_publica_condusef: null,',
  "    verificado_por: 'XX',",
  '  },',
  '];',
  '',
  '// enlaceSipres: ponlo solo cuando hayas verificado la dirección. canalesCobranza: texto con teléfonos/enlaces oficiales verificados.',
  'const CONFIG = { enlaceSipres: null, canalesCobranza: null };',
  '',
  '// Nombres de los nodos LLM de extracción (uno por rama). Deben coincidir con los de tu flujo.',
  "const NODOS_EXTRACCION = ['Extraer foto', 'Extraer texto'];",
  '',
  '// ---------------------------------------------------------------------------',
  '// ENTRADAS Y SALIDA',
  '// ---------------------------------------------------------------------------',
  '',
  'const { procesar } = __modulos["procesar"];',
  'const nodoLLM = NODOS_EXTRACCION.find((n) => $(n).isExecuted);',
  'const salidaLLM = nodoLLM ? $(nodoLLM).first().json : null;',
  '// Este nodo va justo después del HTTP Request de CETES: su salida es la respuesta de Banxico (o el error).',
  'const cetesRespuesta = $input.first().json;',
  'const resultado = procesar({',
  '  salidaLLM,',
  '  cetesRespuesta,',
  '  tablaSipres: TABLA_SIPRES,',
  '  config: CONFIG,',
  '  hoy: new Date().toISOString().slice(0, 10),',
  '});',
  'return [{ json: resultado }];',
  '',
].join('\n');

const PIE_ELEGIR = [
  '',
  '// ---------------------------------------------------------------------------',
  '// ENTRADAS Y SALIDA',
  '// ---------------------------------------------------------------------------',
  '',
  'const { elegirRespuesta, textoDeSalidaLLM } = __modulos["respuesta"];',
  "const ctx = $('Procesar').first().json.ctx;",
  '// Este nodo va justo después del LLM de redacción.',
  'const textoLLM = textoDeSalidaLLM($input.first().json);',
  'return [{ json: elegirRespuesta(textoLLM, ctx) }];',
  '',
].join('\n');

function construir() {
  const fuentes = Object.fromEntries(MODULOS.map(([nombre, ruta]) => [nombre, leer(ruta)]));

  let procesar = cabecera('"Procesar"');
  for (const [nombre] of MODULOS) procesar += envolver(nombre, fuentes[nombre], false) + '\n';
  procesar += REQUIRE_MINIMO + '\n';
  procesar += envolver('procesar', leer('flujo/procesar.js'), true);
  procesar += PIE_PROCESAR;

  let elegir = cabecera('"Elegir respuesta"');
  elegir += envolver('respuesta', fuentes.respuesta, false);
  elegir += PIE_ELEGIR;

  return { procesar, elegir };
}

// ---------------------------------------------------------------------------
// Variante webhook: un archivo por nodo Code (ver n8n/nodos/README.md)
// ---------------------------------------------------------------------------

/** Mismo extractor del bloque ```text que usa src/app.js para cargar los prompts. */
function cargarPrompt(relativa) {
  const m = leer(relativa).match(/\x60{3}text\s*([\s\S]*?)\x60{3}/);
  if (!m) throw new Error(`No se pudo cargar el prompt ${relativa}`);
  return m[1].trim();
}

const LEER_OPCIONAL = [
  '// Lee un nodo que puede no haberse ejecutado (o no existir en el workflow) sin lanzar excepciones.',
  'const leerOpcional = (nombre) => {',
  '  try {',
  '    const nodo = $(nombre);',
  '    if (!nodo.isExecuted) return undefined;',
  '    const primero = nodo.first();',
  '    return primero ? primero.json : undefined;',
  '  } catch (e) {',
  '    return undefined;',
  '  }',
  '};',
].join('\n');

const MODELO_CONFIGURADO = [
  "// Modelo: $env.ADVISOR_MODEL si n8n permite leer variables de entorno; si no, el de por defecto.",
  'const modeloConfigurado = () => {',
  '  try {',
  "    return (typeof $env !== 'undefined' && $env.ADVISOR_MODEL) || undefined;",
  '  } catch (e) {',
  '    return undefined;',
  '  }',
  '};',
].join('\n');

function pieEntradas(lineas) {
  return ['', '// ---------------------------------------------------------------------------', '// ENTRADAS Y SALIDA', '// ---------------------------------------------------------------------------', '', ...lineas, ''].join('\n');
}

/** Definición de cada nodo: módulos que empaqueta (en orden de dependencia) y su zona de entradas/salida. */
function definicionesWebhook() {
  const systemExtraccion = cargarPrompt('extraccion/prompt-extraccion.md');
  const systemRedaccion = cargarPrompt('respuesta/prompt-redaccion.md');
  const tabla = JSON.parse(leer('config/sipres-tabla.json'));
  const config = require(path.join(RAIZ, 'config', 'config.js'));
  const J = (v) => JSON.stringify(v, null, 2);
  const WEBHOOK = ['webhook', 'flujo/webhook.js', false];

  return [
    {
      archivo: 'validar.js',
      titulo: '"Validar"',
      modulos: [WEBHOOK],
      pie: pieEntradas([
        'const { validar } = __modulos["webhook"];',
        '// Va justo después del Webhook: su ítem trae { headers, params, query, body }.',
        'let salida;',
        'try {',
        '  const primero = $input.first();',
        '  salida = validar(primero && primero.json ? primero.json.body : undefined);',
        '} catch (e) {',
        '  salida = validar(undefined);',
        '}',
        'return [{ json: salida }];',
      ]),
    },
    {
      archivo: 'preparar-extraccion.js',
      titulo: '"Preparar extracción"',
      modulos: [WEBHOOK],
      pie: pieEntradas([
        `const SYSTEM_EXTRACCION = ${JSON.stringify(systemExtraccion)};`,
        '',
        MODELO_CONFIGURADO,
        '',
        'const { prepararExtraccion } = __modulos["webhook"];',
        'let salida;',
        'try {',
        "  const solicitud = $('Validar').first().json.solicitud;",
        '  salida = prepararExtraccion(solicitud, { systemExtraccion: SYSTEM_EXTRACCION, modelo: modeloConfigurado() });',
        '} catch (e) {',
        "  salida = { usarLLM: false, extraccion: null, fallo: 'llm_error' };",
        '}',
        'return [{ json: salida }];',
      ]),
    },
    {
      archivo: 'leer-extraccion.js',
      titulo: '"Leer extracción"',
      modulos: [WEBHOOK],
      pie: pieEntradas([
        'const { leerExtraccion, hoyISO } = __modulos["webhook"];',
        '// Con formulario la extracción ya viene en "Preparar extracción"; con texto o imagen la respuesta',
        '// del modelo es la entrada de este nodo (la salida del HTTP Request de extracción).',
        'let salida;',
        'try {',
        "  const previo = $('Preparar extracción').first().json;",
        '  let respuestaLLM = null;',
        '  if (previo.usarLLM) {',
        '    const primero = $input.first();',
        '    respuestaLLM = primero ? primero.json : null;',
        '  }',
        '  salida = leerExtraccion(previo, respuestaLLM, hoyISO());',
        '} catch (e) {',
        '  salida = leerExtraccion(null, null, hoyISO());',
        '}',
        'return [{ json: salida }];',
      ]),
    },
    {
      archivo: 'procesar.js',
      titulo: '"Procesar"',
      modulos: [
        ...MODULOS.map(([n, r]) => [n, r, false]),
        WEBHOOK,
        ['procesar', 'flujo/procesar.js', true],
        ['webhook-procesar', 'flujo/webhook-procesar.js', true],
      ],
      pie: [
        '',
        '// ---------------------------------------------------------------------------',
        '// CONFIGURACIÓN (incrustada desde config/sipres-tabla.json y config/config.js al generar;',
        '// para cambiarla edita esos archivos y vuelve a generar)',
        '// ---------------------------------------------------------------------------',
        '',
        `const TABLA_SIPRES = ${J(tabla)};`,
        '',
        `const CONFIG = ${J(config)};`,
        pieEntradas([
          'const { procesarWebhook } = __modulos["webhook-procesar"];',
          'const { terminal, hoyISO } = __modulos["webhook"];',
          '',
          LEER_OPCIONAL,
          '',
          'let salida;',
          'try {',
          "  const leido = $('Leer extracción').first().json;",
          "  // Opcional: solo existe si el workflow consultó CETES (nodo HTTP 'Leer CETES').",
          "  const cetesRespuesta = leerOpcional('Leer CETES');",
          '  salida = procesarWebhook({ leido, cetesRespuesta, tablaSipres: TABLA_SIPRES, config: CONFIG, hoy: hoyISO() });',
          '} catch (e) {',
          "  salida = { ...terminal('llm_error', hoyISO()), redactarConLLM: false };",
          '}',
          'return [{ json: salida }];',
        ]),
      ].join('\n'),
    },
    {
      archivo: 'preparar-redaccion.js',
      titulo: '"Preparar redacción"',
      modulos: [WEBHOOK],
      pie: pieEntradas([
        `const SYSTEM_REDACCION = ${JSON.stringify(systemRedaccion)};`,
        '',
        MODELO_CONFIGURADO,
        '',
        'const { prepararRedaccion } = __modulos["webhook"];',
        'let salida;',
        'try {',
        "  const ctx = $('Procesar').first().json.resultado.ctx;",
        '  salida = prepararRedaccion(ctx, { systemRedaccion: SYSTEM_REDACCION, modelo: modeloConfigurado() });',
        '} catch (e) {',
        '  salida = { requestBody: null };',
        '}',
        'return [{ json: salida }];',
      ]),
    },
    {
      archivo: 'elegir-respuesta.js',
      titulo: '"Elegir respuesta"',
      modulos: [
        ['respuesta', 'respuesta/respuesta.js', false],
        WEBHOOK,
        ['webhook-redaccion', 'flujo/webhook-redaccion.js', true],
      ],
      pie: pieEntradas([
        'const { elegirRedaccion } = __modulos["webhook-redaccion"];',
        '// Va justo después del HTTP Request de redacción: su salida es la respuesta de Anthropic (o el error).',
        'let salida;',
        'try {',
        '  const primero = $input.first();',
        "  const resultado = $('Procesar').first().json.resultado;",
        '  salida = elegirRedaccion(primero ? primero.json : null, resultado);',
        '} catch (e) {',
        "  salida = { texto: '', origen: 'plantilla', motivo: 'llm_error', fallas: [], llmError: true };",
        '}',
        'return [{ json: salida }];',
      ]),
    },
    {
      archivo: 'armar-respuesta.js',
      titulo: '"Armar respuesta"',
      modulos: [WEBHOOK],
      pie: pieEntradas([
        'const { armarRespuesta, terminal, hoyISO } = __modulos["webhook"];',
        '',
        LEER_OPCIONAL,
        '',
        'let salida;',
        'try {',
        "  const procesado = $('Procesar').first().json;",
        "  // Opcional: solo existe si hubo redacción con LLM.",
        "  const eleccion = leerOpcional('Elegir respuesta');",
        '  salida = armarRespuesta(procesado, eleccion);',
        '} catch (e) {',
        "  const t = terminal('llm_error', hoyISO());",
        '  salida = { status: t.status, body: t.body, log: t.log };',
        '}',
        '// Única línea de registro: sin texto, imagen ni respuesta del modelo.',
        'console.log(JSON.stringify(salida.log));',
        'return [{ json: salida }];',
      ]),
    },
  ];
}

function construirWebhook() {
  const salida = {};
  for (const def of definicionesWebhook()) {
    let codigo = cabecera(def.titulo);
    let hayRequire = false;
    for (const [nombre, ruta, conRequire] of def.modulos) {
      if (conRequire && !hayRequire) {
        codigo += REQUIRE_MINIMO + '\n';
        hayRequire = true;
      }
      codigo += envolver(nombre, leer(ruta), conRequire) + '\n';
    }
    codigo += def.pie;
    salida[def.archivo] = codigo;
  }
  return salida;
}

function escribir() {
  const { procesar, elegir } = construir();
  fs.mkdirSync(SALIDA, { recursive: true });
  fs.writeFileSync(path.join(SALIDA, 'procesar.js'), procesar);
  fs.writeFileSync(path.join(SALIDA, 'elegir-respuesta.js'), elegir);
  const webhook = construirWebhook();
  fs.mkdirSync(SALIDA_WEBHOOK, { recursive: true });
  for (const [archivo, codigo] of Object.entries(webhook)) fs.writeFileSync(path.join(SALIDA_WEBHOOK, archivo), codigo);
  return { procesar: procesar.length, elegir: elegir.length, webhook: Object.keys(webhook).length };
}

if (require.main === module) {
  const t = escribir();
  console.log(`n8n/nodos/procesar.js (${t.procesar} caracteres) y n8n/nodos/elegir-respuesta.js (${t.elegir} caracteres)`);
  console.log(`n8n/nodos/webhook/: ${t.webhook} nodos`);
}

module.exports = { construir, construirWebhook, escribir, SALIDA, SALIDA_WEBHOOK };
