'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { validate, formExtraction, createApp } = require('../src/app');
const W = require('./webhook');
const { procesarWebhook, normalizarCetes } = require('./webhook-procesar');
const { elegirRedaccion } = require('./webhook-redaccion');

// Generador pseudoaleatorio determinista (sin dependencias).
function prng(semilla) {
  let s = semilla >>> 0;
  return () => { s = (Math.imul(s, 1664525) + 1013904223) >>> 0; return s / 2 ** 32; };
}

test('esBase64Valido equivale a la comprobación con Buffer de app.js (aleatorio y casos límite)', () => {
  const buffer = (x) => typeof x === 'string' && x.length > 0 && x.length % 4 === 0
    && /^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$/.test(x) && Buffer.from(x, 'base64').toString('base64') === x;
  const alfabeto = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/=-_ ';
  const r = prng(42);
  for (let i = 0; i < 20000; i++) {
    const largo = Math.floor(r() * 13);
    let x = '';
    for (let j = 0; j < largo; j++) x += alfabeto[Math.floor(r() * (i % 3 === 0 ? alfabeto.length : 66 - 4))];
    if (i % 5 === 0) x = x.slice(0, Math.max(0, x.length - (x.length % 4))) + (['==', '=', ''][i % 3]);
    assert.equal(W.esBase64Valido(x), buffer(x), JSON.stringify(x));
  }
  for (const x of ['', 'aA==', 'aB==', 'aQ==', 'YQ==', 'YR==', 'YWI=', 'YWJ=', 'YWJj', 'YWJjZA==', 'aW1hZ2U=', 'U0VDUkVU', null, undefined, 5, {}]) {
    assert.equal(W.esBase64Valido(x), buffer(x), String(x));
  }
  for (const x of ['YQ==', 'YWI=', 'YWJj', 'YWJjZA==', 'aW1hZ2U=']) assert.equal(W.bytesDeBase64(x), Buffer.from(x, 'base64').length);
});

test('validar da el mismo veredicto y los mismos campos que validate() de app.js', async () => {
  const cuerpos = [
    undefined, null, [], 'x', 5, {}, { messages: [] }, { messages: 'x' }, { messages: [null] }, { messages: [{}] },
    { messages: [{ text: 'hola' }] }, { messages: [{ text: 5 }] }, { messages: null, image: null, form: null },
    { messages: [{ text: 'x'.repeat(2001) }, { text: ' ' }] },
    { image: null }, { image: {} }, { image: { mediaType: 'image/png' } }, { image: { mediaType: 'image/png', dataBase64: 'aW1hZ2U=' } },
    { image: { mediaType: 'image/gif', dataBase64: 'aW1hZ2U=' } },
    { form: null }, { form: 5 }, { form: {} }, { form: { kind: 'cobranza' } }, { form: { kind: 'tienda' } },
    { form: { kind: 'tienda', cashPrice: 1, payment: '2.5', periodicity: 'mensual', numberOfPayments: 3 } },
    { form: { kind: 'tienda', cashPrice: -1, payment: '2.555', periodicity: 'anual', numberOfPayments: 0 } },
    { form: { kind: 'prestamo' } },
    { form: { kind: 'prestamo', lenderName: 'A', offeredAmount: '1', depositedAmount: '1', totalToPay: '1', termDays: 1, asksAdvance: 'si' } },
    { messages: [{ text: 'x' }], form: { kind: 'cobranza' }, image: { mediaType: 'image/png', dataBase64: 'aW1hZ2U=' } },
  ];
  for (const cuerpo of cuerpos) {
    const esperado = await createApp({ env: {}, hoy: () => '2026-12-09' }).handle({ method: 'POST', url: '/advise', body: cuerpo });
    const obtenido = W.validar(cuerpo);
    if (esperado.status === 400) assert.deepEqual({ status: obtenido.status, body: obtenido.body, ok: obtenido.ok }, { status: 400, body: esperado.body, ok: false }, JSON.stringify(cuerpo));
    else assert.equal(obtenido.ok, true, JSON.stringify(cuerpo));
  }
  // Lo que app.js exporta como validate() coincide con los campos de validar() sobre cuerpos sin nulos.
  const cuerpo = { form: { kind: 'tienda' } };
  assert.deepEqual(W.validar(cuerpo).body.error.fields, validate(cuerpo));
});

test('validar rechaza una imagen de más de 4 MiB y acepta una de exactamente 4 MiB', () => {
  const exacto = Buffer.alloc(4 * 1024 * 1024).toString('base64');
  const masUno = Buffer.alloc(4 * 1024 * 1024 + 1).toString('base64');
  assert.equal(W.validar({ image: { mediaType: 'image/png', dataBase64: exacto } }).ok, true);
  const r = W.validar({ image: { mediaType: 'image/png', dataBase64: masUno } });
  assert.equal(r.ok, false);
  assert.equal(r.body.error.fields[0].message, 'La imagen supera 4 MiB.');
});

test('validar: ruta formulario o llm, y la solicitud normalizada no lleva null', () => {
  assert.equal(W.validar({ form: { kind: 'cobranza' }, messages: null }).ruta, 'formulario');
  const v = W.validar({ messages: [{ text: 'hola' }], image: null, form: null });
  assert.equal(v.ruta, 'llm');
  assert.deepEqual(v.solicitud, { messages: [{ text: 'hola' }] });
  assert.equal(W.validar('{"form":{"kind":"cobranza"}}').ok, true, 'un cuerpo JSON recibido como texto se interpreta');
  assert.equal(W.validar('no es json').ok, false);
});

test('extraccionFormulario es idéntica a extraction() de app.js', () => {
  const formularios = [
    { kind: 'tienda', cashPrice: '100', payment: '10', periodicity: 'semanal', numberOfPayments: 12 },
    { kind: 'tienda', product: 'TV', cashPrice: '7999.00', downPayment: '500', payment: '149.00', periodicity: 'diario', numberOfPayments: 3, initialFee: '0', periodicFee: '9' },
    { kind: 'tienda', cashPrice: 1, payment: 2, periodicity: 'mensual', numberOfPayments: 2, initialFee: '5', periodicFee: '6.5' },
    { kind: 'prestamo', lenderName: 'A', offeredAmount: '3000', depositedAmount: '2100', totalToPay: '3600', termDays: 7 },
    { kind: 'prestamo', lenderName: 'A', legalName: 'A SA', offeredAmount: '1', depositedAmount: '1', totalToPay: '1', termDays: 30, pressure: true },
    { kind: 'prestamo', lenderName: 'A', offeredAmount: '1', depositedAmount: '1', totalToPay: '1', termDays: 30, asksPhotos: true, asksContacts: false },
    { kind: 'cobranza' },
  ];
  for (const f of formularios) assert.deepEqual(W.extraccionFormulario(f), formExtraction(f), JSON.stringify(f));
});

test('prepararExtraccion: formulario sin LLM; texto/imagen arman la petición a Anthropic con el modelo y max_tokens de app.js', () => {
  const sys = 'SISTEMA';
  assert.deepEqual(W.prepararExtraccion({ form: { kind: 'cobranza' } }, { systemExtraccion: sys }), { usarLLM: false, extraccion: formExtraction({ kind: 'cobranza' }) });
  const r = W.prepararExtraccion({ messages: [{ text: 'a' }, { text: 'b' }], image: { mediaType: 'image/png', dataBase64: 'aW1hZ2U=' } }, { systemExtraccion: sys });
  assert.deepEqual(r, {
    usarLLM: true,
    requestBody: {
      model: 'claude-haiku-5-5', max_tokens: 1800, system: sys,
      messages: [{ role: 'user', content: [{ type: 'image', source: { type: 'base64', media_type: 'image/png', data: 'aW1hZ2U=' } }, { type: 'text', text: 'a\nb' }] }],
    },
  });
  assert.equal(W.prepararExtraccion({ messages: [{ text: 'a' }] }, { systemExtraccion: sys, modelo: 'otro-modelo' }).requestBody.model, 'otro-modelo');
});

test('prepararRedaccion: system, ctx como JSON y max_tokens 1200', () => {
  const ctx = { color: 'rojo', n: 1 };
  assert.deepEqual(W.prepararRedaccion(ctx, { systemRedaccion: 'S' }).requestBody, {
    model: 'claude-haiku-5-5', max_tokens: 1200, system: 'S', messages: [{ role: 'user', content: [{ type: 'text', text: JSON.stringify(ctx) }] }],
  });
});

test('textoDeAnthropic y detección de credencial inválida', () => {
  assert.deepEqual(W.textoDeAnthropic({ content: [{ type: 'text', text: 'hola' }] }), { ok: true, texto: 'hola' });
  for (const vacio of [null, undefined, 'x', {}, { content: [] }, { content: [{ text: '  ' }] }, { content: [{ type: 'tool_use' }] }, { error: { message: 'boom', httpCode: '500' } }]) {
    assert.deepEqual(W.textoDeAnthropic(vacio), { ok: false, motivo: 'proveedor' }, JSON.stringify(vacio));
  }
  for (const auth of [{ error: { httpCode: '401' } }, { statusCode: 403 }, { status: 401 }, { error: { status: 401 } }, { type: 'error', error: { type: 'authentication_error' } }, { type: 'error', error: { type: 'permission_error' } }, { error: { message: 'Credentials not found' } }, { error: 'Unauthorized' }]) {
    assert.deepEqual(W.textoDeAnthropic(auth), { ok: false, motivo: 'no_configurado' }, JSON.stringify(auth));
  }
  assert.equal(W.esFalloDeAutenticacion({ error: { httpCode: '429', message: 'rate limit' } }), false);
});

test('leerExtraccion: formulario, JSON válido, y todas las fallas dan terminal sin lanzar', () => {
  const hoy = '2026-12-09';
  const form = W.prepararExtraccion({ form: { kind: 'cobranza' } }, {});
  assert.deepEqual(W.leerExtraccion(form, null, hoy), { estado: 'ok', extraccion: form.extraccion, usoLLM: false, consultarCetes: false });
  const llm = { usarLLM: true, requestBody: {} };
  const ok = W.leerExtraccion(llm, { content: [{ text: '{"tipo_entrada":"etiqueta_tienda"}' }] }, hoy);
  assert.deepEqual(ok, { estado: 'ok', extraccion: { tipo_entrada: 'etiqueta_tienda' }, usoLLM: true, consultarCetes: true });
  const esperadoError = W.terminal('llm_error', hoy);
  for (const [previo, respuesta] of [[llm, { content: [{ text: '{' }] }], [llm, null], [llm, { content: [{ text: 'null' }] }], [{ usarLLM: false, extraccion: null }, null], [null, null], [{ fallo: 'llm_error' }, null], [undefined, undefined]]) {
    const r = W.leerExtraccion(previo, respuesta, hoy);
    assert.equal(r.estado, 'terminal');
    assert.equal(r.terminal, true);
    assert.equal(r.consultarCetes, false);
    assert.deepEqual(r.body, esperadoError.body);
    assert.deepEqual(r.log, { fecha: hoy, tipo_entrada: 'desconocido', semaforo: 'n.a.', estado_sipres: 'n.a.' });
  }
  const sinClave = W.leerExtraccion(llm, { error: { httpCode: '401' } }, hoy);
  assert.deepEqual(sinClave.body.warnings, ['llm_not_configured']);
  assert.match(sinClave.body.text, /formulario guiado/);
});

test('procesarWebhook: reenvía el terminal, no redacta con LLM el formulario y nunca lanza', () => {
  const hoy = '2026-12-09';
  const term = W.leerExtraccion(null, null, hoy);
  const p = procesarWebhook({ leido: term, hoy });
  assert.equal(p.terminal, true);
  assert.equal(p.redactarConLLM, false);
  assert.deepEqual(p.body, term.body);
  const form = W.leerExtraccion(W.prepararExtraccion({ form: { kind: 'tienda', cashPrice: '7999', payment: '149', periodicity: 'semanal', numberOfPayments: 104 } }, {}), null, hoy);
  const pf = procesarWebhook({ leido: form, tablaSipres: [], config: {}, hoy });
  assert.equal(pf.terminal, false);
  assert.equal(pf.resultado.accion, 'redactar');
  assert.equal(pf.redactarConLLM, false, 'el formulario no usa el LLM de redacción');
  assert.equal(pf.tipoExtraido, 'etiqueta_tienda');
  const conLLM = procesarWebhook({ leido: { ...form, usoLLM: true }, tablaSipres: [], config: {}, hoy });
  assert.equal(conLLM.redactarConLLM, true);
  for (const roto of [undefined, null, {}, { estado: 'ok', extraccion: null }, { estado: 'ok', extraccion: 5 }]) {
    const r = procesarWebhook({ leido: roto, tablaSipres: [], config: {}, hoy });
    assert.equal(typeof r, 'object');
  }
  assert.deepEqual(procesarWebhook({ leido: { estado: 'ok', extraccion: null }, hoy }).body.warnings, ['llm_error']);
});

test('normalizarCetes renombra SF282 a SF43936 sin tocar otras series ni la entrada', () => {
  const entrada = { bmx: { series: [{ idSerie: 'SF282' }, { idSerie: 'OTRA' }, null] } };
  const copia = JSON.parse(JSON.stringify(entrada));
  const r = normalizarCetes(entrada);
  assert.deepEqual(r.bmx.series, [{ idSerie: 'SF43936' }, { idSerie: 'OTRA' }, null]);
  assert.deepEqual(entrada, copia);
  assert.equal(normalizarCetes(undefined), undefined);
  assert.deepEqual(normalizarCetes({ error: true }), { error: true });
});

test('elegirRedaccion: plantilla con llmError si el proveedor falla; acepta o rechaza el texto con el verificador', () => {
  const R = require('../respuesta/respuesta');
  const procesado = procesarWebhook({
    leido: W.leerExtraccion(W.prepararExtraccion({ form: { kind: 'tienda', cashPrice: '7999', payment: '149', periodicity: 'semanal', numberOfPayments: 104 } }, {}), null, 'x'),
    tablaSipres: [], config: {}, hoy: 'x',
  });
  const { resultado } = procesado;
  const bueno = elegirRedaccion({ content: [{ text: R.plantillaDesdeContexto(resultado.ctx) }] }, resultado);
  assert.deepEqual([bueno.origen, bueno.llmError], ['llm', false]);
  const malo = elegirRedaccion({ content: [{ text: 'Es un fraude' }] }, resultado);
  assert.deepEqual([malo.origen, malo.llmError, malo.texto], ['plantilla', false, resultado.plantilla]);
  for (const falla of [null, undefined, {}, { error: { message: 'x' } }, { content: [] }]) {
    const r = elegirRedaccion(falla, resultado);
    assert.deepEqual([r.origen, r.llmError, r.texto], ['plantilla', true, resultado.plantilla]);
  }
  assert.doesNotThrow(() => elegirRedaccion(null, undefined));
});

test('armarRespuesta: terminal tal cual; resultado mapeado como mapResult de app.js', () => {
  const term = W.leerExtraccion(null, null, 'h');
  assert.deepEqual(W.armarRespuesta({ ...term, redactarConLLM: false }), { status: 200, body: term.body, log: term.log });
  const base = { accion: 'responder', texto: 'T', motivo: 'x', log: { tipo_entrada: 'cobranza' }, advertencias: ['a'] };
  assert.deepEqual(W.mapearResultado(base), { action: 'clarify', text: 'T', semaphore: null, kind: 'cobranza', warnings: ['a'] });
  assert.equal(W.mapearResultado({ ...base, motivo: 'plantilla_modulo_c' }).action, 'answer');
  assert.equal(W.mapearResultado({ accion: 'responder', texto: '', log: {} }, 'oferta_credito').kind, 'prestamo');
  assert.equal(W.mapearResultado({ accion: 'responder', texto: '', log: {} }).kind, 'unknown');
});
