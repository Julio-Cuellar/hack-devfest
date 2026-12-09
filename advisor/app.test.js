'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { createApp } = require('./src/app');

const tienda = { kind: 'tienda', product: 'TV', cashPrice: '7999.00', downPayment: '0', payment: '149.00', periodicity: 'semanal', numberOfPayments: 104, initialFee: '0', periodicFee: '0' };
const prestamo = { kind: 'prestamo', lenderName: 'Marca de Ejemplo', offeredAmount: '3000', depositedAmount: '2100', totalToPay: '3600', termDays: 7, asksAdvance: true, asksContacts: true, asksPhotos: false, pressure: true };
const post = (body, opts={}) => createApp({ hoy: () => '2026-12-09', ...opts }).handle({ method: 'POST', url: '/advise', body });
const ok = (json) => ({ ok: true, status: 200, json: async () => json });
const anthropic = (text) => ok({ content: [{ type: 'text', text }] });
const jsonText = (obj) => JSON.stringify(obj);

test('GET /health reports model availability', async () => {
  assert.deepEqual(await createApp({ env: {} }).handle({ method: 'GET', url: '/health' }), { status: 200, body: { ok: true, llm: false } });
  assert.equal((await createApp({ env: { ANTHROPIC_API_KEY: 'synthetic' } }).handle({ method: 'GET', url: '/health' })).body.llm, true);
});

test('tienda T1 calculates the expected total and red semaphore', async () => {
  const r = await post({ form: tienda });
  assert.equal(r.status, 200); assert.equal(r.body.semaphore, 'red'); assert.match(r.body.text, /\$15,496/); assert.equal(r.body.kind, 'tienda');
});
test('T8 loan uses the deposited amount as the amount received', async () => {
  const r = await post({ form: { kind: 'prestamo', lenderName: 'Marca de Ejemplo', offeredAmount: '3000', depositedAmount: '2100', totalToPay: '3600', termDays: 7 } });
  assert.equal(r.status, 200); assert.equal(r.body.kind, 'prestamo'); assert.equal(r.body.semaphore, 'red');
  assert.match(r.body.text, /\$3,600/); assert.match(r.body.text, /\$2,100/);
});
test('loan form maps risk flags into the existing processing flow', async () => {
  const r = await post({ form: prestamo });
  assert.equal(r.status, 200); assert.equal(r.body.kind, 'prestamo'); assert.equal(r.body.semaphore, 'red');
  assert.match(r.body.text, /anticipo|contactos|urgencia/i);
});
test('collection form returns the collection guidance', async () => {
  const r = await post({ form: { kind: 'cobranza' } });
  assert.equal(r.status, 200); assert.equal(r.body.kind, 'cobranza'); assert.match(r.body.text, /Condusef/);
});
test('form input ignores the model even when configured', async () => {
  let calls = 0;
  await post({ form: tienda }, { env: { ANTHROPIC_API_KEY: 'synthetic' }, fetchImpl: async () => { calls++; throw Error('no'); } });
  assert.equal(calls, 0);
});
test('invalid form is 400 with a fields list', async () => {
  const r = await post({ form: { kind: 'tienda' } });
  assert.equal(r.status, 400); assert.equal(r.body.error.code, 'validation_failed'); assert.ok(Array.isArray(r.body.error.fields));
});
test('empty request is rejected', async () => { assert.equal((await post({})).status, 400); });
test('message count and length limits are enforced', async () => {
  assert.equal((await post({ messages: Array.from({ length: 11 }, () => ({ text: 'x' })) })).status, 400);
  assert.equal((await post({ messages: [{ text: 'x'.repeat(2001) }] })).status, 400);
});
test('image type and base64 are validated', async () => {
  assert.equal((await post({ image: { mediaType: 'image/gif', dataBase64: 'aA==' } })).status, 400);
  assert.equal((await post({ image: { mediaType: 'image/png', dataBase64: '***' } })).status, 400);
});
test('no key returns guided form clarification', async () => {
  const r = await post({ messages: [{ text: 'oferta' }] });
  assert.equal(r.status, 200); assert.equal(r.body.action, 'clarify'); assert.equal(r.body.semaphore, null); assert.equal(r.body.kind, 'unknown'); assert.deepEqual(r.body.warnings, ['llm_not_configured']);
});
test('model extraction followed by deterministic template', async () => {
  const extraction = { tipo_entrada: 'etiqueta_tienda', confianza_extraccion: .92, producto: { descripcion: 'TV', precio_contado: 7999, tienda: null }, credito: { otorgante_nombre_comercial: null, otorgante_razon_social: null, monto_ofrecido: null, monto_depositado: null, enganche: 0, abono: 149, periodicidad: 'semanal', numero_pagos: 104, plazo_dias: null, monto_total_a_pagar: null, comisiones: [], seguros: [], cat_publicado: null }, senales_riesgo: {}, datos_faltantes: [] };
  let calls = 0;
  const r = await post({ messages: [{ text: 'dato reconocible' }] }, { env: { ANTHROPIC_API_KEY: 'synthetic' }, fetchImpl: async () => { calls++; return anthropic(jsonText(extraction)); } });
  assert.equal(calls, 2); assert.equal(r.status, 200); assert.equal(r.body.kind, 'tienda'); assert.match(r.body.text, /\$15,496/);
});
test('valid redaction is accepted after the deterministic extraction and calculation', async () => {
  const extraction = { tipo_entrada: 'etiqueta_tienda', confianza_extraccion: .92, producto: { descripcion: null, precio_contado: 7999 }, credito: { enganche: 0, abono: 149, periodicidad: 'semanal', numero_pagos: 104 }, senales_riesgo: {}, datos_faltantes: [] };
  let calls = 0;
  const r = await post({ messages: [{ text: 'x' }] }, { env: { ANTHROPIC_API_KEY: 'synthetic' }, fetchImpl: async (_url, options) => {
    calls++;
    if (calls === 1) return anthropic(jsonText(extraction));
    const payload = JSON.parse(options.body);
    const ctx = JSON.parse(payload.messages[0].content[0].text);
    const { plantillaDesdeContexto } = require('./respuesta/respuesta');
    return anthropic(plantillaDesdeContexto(ctx));
  } });
  assert.equal(calls, 2); assert.equal(r.status, 200); assert.equal(r.body.action, 'answer'); assert.match(r.body.text, /\$15,496/);
});
test('invalid redaction falls back to the deterministic template', async () => {
  const extraction = { tipo_entrada: 'etiqueta_tienda', confianza_extraccion: .92, producto: { descripcion: null, precio_contado: 7999 }, credito: { enganche: 0, abono: 149, periodicidad: 'semanal', numero_pagos: 104 }, senales_riesgo: {}, datos_faltantes: [] };
  let calls = 0;
  const r = await post({ messages: [{ text: 'hey' }] }, { env: { ANTHROPIC_API_KEY: 'synthetic' }, fetchImpl: async () => { calls++; return anthropic(calls === 1 ? jsonText(extraction) : 'redacción inventada'); } });
  assert.equal(calls, 2); assert.equal(r.status, 200); assert.match(r.body.text, /\$15,496/);
});
test('model failures return clarify without provider details', async () => {
  for (const fetchImpl of [async () => { throw Error('PRIVATE_PROVIDER_BODY'); }, async () => ({ ok: false, status: 500, json: async () => ({ error: 'PRIVATE_PROVIDER_BODY' }) }), async () => ok({ content: [{ text: '{' }] })]) {
    const r = await post({ messages: [{ text: 'x' }] }, { env: { ANTHROPIC_API_KEY: 'synthetic' }, fetchImpl });
    assert.equal(r.status, 200); assert.equal(r.body.action, 'clarify'); assert.deepEqual(r.body.warnings, ['llm_error']); assert.ok(!JSON.stringify(r).includes('PRIVATE_PROVIDER_BODY'));
  }
});
test('image and user text are sent only as user content, never system prompts', async () => {
  const seen = [];
  const extraction = { tipo_entrada: 'desconocido', confianza_extraccion: 0.9, producto: {}, credito: {}, senales_riesgo: {}, datos_faltantes: [] };
  await post({ messages: [{ text: 'TEXT_MARKER' }], image: { mediaType: 'image/png', dataBase64: 'aW1hZ2U=' } }, { env: { ANTHROPIC_API_KEY: 'synthetic' }, fetchImpl: async (_u, o) => { seen.push(JSON.parse(o.body)); return anthropic(jsonText(extraction)); } });
  assert.ok(seen[0].messages[0].content.some(x => x.text === 'TEXT_MARKER'));
  assert.ok(seen[0].messages[0].content.some(x => x.type === 'image' && x.source.data === 'aW1hZ2U='));
  assert.ok(!JSON.stringify(seen.map(x => x.system)).includes('TEXT_MARKER'));
});
test('CETES calls Banxico only with token and uses fallback warning when it fails', async () => {
  const extraction = { tipo_entrada: 'etiqueta_tienda', confianza_extraccion: .92, producto: { descripcion: null, precio_contado: 7999 }, credito: { enganche: 0, abono: 149, periodicidad: 'semanal', numero_pagos: 104 }, senales_riesgo: {}, datos_faltantes: [] };
  const calls = [];
  const r = await post({ messages: [{ text: 'x' }] }, { env: { ANTHROPIC_API_KEY: 'synthetic', BANXICO_TOKEN: 'synthetic' }, fetchImpl: async (url, options) => { calls.push([url, options]); return calls.length === 1 ? anthropic(jsonText(extraction)) : Promise.reject(Error('offline')); } });
  assert.ok(calls.some(([url]) => String(url).includes('banxico.org.mx'))); assert.equal(r.status, 200); assert.ok(r.body.warnings.some(x => x.startsWith('cetes_respaldo:')));
});
test('privacy: only anonymous four-key query log is written', async () => {
  const logs = [], errors = [];
  const oldLog = console.log, oldError = console.error;
  console.log = (...a) => logs.push(a.join(' ')); console.error = (...a) => errors.push(a.join(' '));
  try { await post({ messages: [{ text: 'SECRET_TEXT_XYZ' }], image: { mediaType: 'image/png', dataBase64: 'U0VDUkVUX0lNQUdFX1hZWg==' } }); }
  finally { console.log = oldLog; console.error = oldError; }
  assert.equal(errors.length, 0); assert.equal(logs.length, 1);
  const line = JSON.parse(logs[0]); assert.deepEqual(Object.keys(line).sort(), ['fecha','tipo_entrada','semaforo','estado_sipres'].sort());
  assert.ok(!logs.join('').includes('SECRET_TEXT_XYZ')); assert.ok(!logs.join('').includes('U0VDUkVUX0lNQUdFX1hZWg=='));
});

test('optional fields sent as null (as the Spring gateway does with a form) are treated as absent', async () => {
  const r = await post({ messages: null, image: null, form: { kind: 'cobranza' } });
  assert.equal(r.status, 200);
  assert.equal(r.body.kind, 'cobranza');
});
test('null messages without image or form is a validation error, not a crash', async () => {
  const r = await post({ messages: null, image: null, form: null });
  assert.equal(r.status, 400); // el servicio Node usa 400; la puerta Spring lo traduce a 422
  assert.equal(r.body.error.fields[0].field, 'messages');
});
