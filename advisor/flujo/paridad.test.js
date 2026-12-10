'use strict';

/**
 * Paridad: la cadena de nodos Code generados (n8n/nodos/webhook) debe dar lo mismo que
 * createApp().handle() de src/app.js para la misma entrada, con el LLM y CETES simulados.
 */

const test = require('node:test');
const assert = require('node:assert/strict');
const { createApp } = require('../src/app');
const R = require('../respuesta/respuesta');
const { ejecutarCadena } = require('./ejecutor-n8n');

const HOY = '2026-12-09';

const tienda = { kind: 'tienda', product: 'TV', cashPrice: '7999.00', downPayment: '0', payment: '149.00', periodicity: 'semanal', numberOfPayments: 104, initialFee: '0', periodicFee: '0' };
const tiendaConCargos = { kind: 'tienda', cashPrice: '12000', downPayment: '1500.50', payment: '620', periodicity: 'quincenal', numberOfPayments: 24, initialFee: '250', periodicFee: '15.5' };
const prestamo = { kind: 'prestamo', lenderName: 'Marca de Ejemplo', offeredAmount: '3000', depositedAmount: '2100', totalToPay: '3600', termDays: 7, asksAdvance: true, asksContacts: true, asksPhotos: false, pressure: true };
const prestamoDesconocido = { kind: 'prestamo', lenderName: 'Rapidito Express', legalName: 'Rapidito SA de CV', offeredAmount: '5000', depositedAmount: '5000', totalToPay: '5200', termDays: 30 };

const ctxDe = (payload) => JSON.parse(payload.messages[0].content[0].text);
const extraccionTienda = { tipo_entrada: 'etiqueta_tienda', confianza_extraccion: 0.92, producto: { descripcion: 'TV', precio_contado: 7999, tienda: null }, credito: { otorgante_nombre_comercial: null, otorgante_razon_social: null, monto_ofrecido: null, monto_depositado: null, enganche: 0, abono: 149, periodicidad: 'semanal', numero_pagos: 104, plazo_dias: null, monto_total_a_pagar: null, comisiones: [], seguros: [], cat_publicado: null }, senales_riesgo: {}, datos_faltantes: [] };
const extraccionPrestamo = { tipo_entrada: 'oferta_credito', confianza_extraccion: 0.88, producto: {}, credito: { otorgante_nombre_comercial: 'Marca de Ejemplo', otorgante_razon_social: null, monto_ofrecido: 3000, monto_depositado: 2100, periodicidad: 'unico', numero_pagos: 1, plazo_dias: 7, monto_total_a_pagar: 3600, comisiones: [], seguros: [], cat_publicado: null }, senales_riesgo: { pide_permiso_contactos: true, texto_evidencia: ['pide acceso a tus contactos'] }, datos_faltantes: [] };
const textoAnthropic = (t) => ({ content: [{ type: 'text', text: t }] });
const json = (o) => textoAnthropic(JSON.stringify(o));

/** LLM simulado: extracción con `extraccion`, redacción con `redaccion(ctx)`. Es la misma función para app y cadena. */
const modelo = ({ extraccion, redaccion = (ctx) => R.plantillaDesdeContexto(ctx) } = {}) => async (payload) => {
  if (payload.max_tokens === 1800) return typeof extraccion === 'function' ? extraccion(payload) : json(extraccion);
  return redaccion(ctxDe(payload));
};

const CETES_OK = { bmx: { series: [{ idSerie: 'SF282', titulo: 'Cetes 28', datos: [{ fecha: '03/12/2026', dato: '7.05' }] }] } };

async function conApp(body, { llm, cetes, conClave = true }) {
  const logs = [];
  const peticiones = [];
  const fetchImpl = async (url, options) => {
    if (String(url).includes('banxico')) {
      const r = await cetes();
      return { ok: true, status: 200, json: async () => JSON.parse(JSON.stringify(r)) };
    }
    const payload = JSON.parse(options.body);
    peticiones.push({ etapa: payload.max_tokens === 1800 ? 'extraccion' : 'redaccion', requestBody: payload });
    const r = await llm(payload);
    if (r && r.__http) return { ok: false, status: r.__http.status, json: async () => ({}) };
    return { ok: true, status: 200, json: async () => JSON.parse(JSON.stringify(r)) };
  };
  const env = conClave ? { ANTHROPIC_API_KEY: 'synthetic', ...(cetes ? { BANXICO_TOKEN: 'synthetic' } : {}) } : {};
  const viejo = console.log;
  console.log = (...a) => logs.push(a.join(' '));
  let r;
  try { r = await createApp({ env, fetchImpl, hoy: () => HOY }).handle({ method: 'POST', url: '/advise', body }); }
  finally { console.log = viejo; }
  return { status: r.status, body: r.body, logs, peticiones };
}

async function comparar(nombre, body, { llm, cetes, conClave = true } = {}) {
  const esperado = await conApp(body, { llm: llm || (async () => { throw new Error('sin LLM'); }), cetes, conClave });
  // Sin clave el proveedor contesta 401 (credencial vacía o REEMPLAZAR en n8n).
  const llmCadena = conClave ? llm : async () => ({ __http: { status: 401 } });
  const obtenido = await ejecutarCadena({ body, llm: llmCadena, cetes });
  assert.deepEqual({ status: obtenido.status, body: obtenido.body }, { status: esperado.status, body: esperado.body }, `${nombre}: respuesta distinta`);
  assert.deepEqual(obtenido.logs.map((l) => JSON.parse(l)), esperado.logs.map((l) => JSON.parse(l)), `${nombre}: registro distinto`);
  // Mismas peticiones a Anthropic (modelo, max_tokens, system, mensajes) cuando las hay.
  if (conClave) assert.deepEqual(obtenido.peticiones, esperado.peticiones, `${nombre}: la petición a Anthropic difiere`);
  return { esperado, obtenido };
}

// ---------- formulario guiado: sin LLM, aunque haya clave ----------

for (const [nombre, form] of [['tienda', tienda], ['tienda con cargos y enganche', tiendaConCargos], ['préstamo con señales', prestamo], ['préstamo de entidad desconocida', prestamoDesconocido], ['cobranza', { kind: 'cobranza' }]]) {
  test(`formulario ${nombre}: misma respuesta que /advise y sin llamar al LLM`, async () => {
    const { obtenido, esperado } = await comparar(nombre, { form }, { llm: modelo({ extraccion: {} }) });
    assert.equal(obtenido.peticiones.length, 0);
    assert.equal(esperado.peticiones.length, 0);
    assert.equal(obtenido.status, 200);
    assert.ok(!obtenido.ejecutados.includes('Extraer'));
    assert.ok(!obtenido.ejecutados.includes('Preparar redacción'));
  });
  test(`formulario ${nombre}: responde completo sin clave de Anthropic`, async () => {
    const { obtenido } = await comparar(nombre, { form }, { conClave: false });
    assert.equal(obtenido.status, 200);
    assert.ok(!obtenido.body.warnings.includes('llm_not_configured'));
    assert.ok(obtenido.body.text.length > 20);
  });
}

test('formulario: resultados esperados de la demo (T1 rojo con $15,496, T8 con depósito de $2,100, cobranza)', async () => {
  const t1 = (await ejecutarCadena({ body: { form: tienda } })).body;
  assert.equal(t1.semaphore, 'red');
  assert.equal(t1.kind, 'tienda');
  assert.match(t1.text, /\$15,496/);
  const t8 = (await ejecutarCadena({ body: { form: { kind: 'prestamo', lenderName: 'Marca de Ejemplo', offeredAmount: '3000', depositedAmount: '2100', totalToPay: '3600', termDays: 7 } } })).body;
  assert.equal(t8.kind, 'prestamo');
  assert.match(t8.text, /\$3,600/);
  assert.match(t8.text, /\$2,100/);
  const c = (await ejecutarCadena({ body: { form: { kind: 'cobranza' } } })).body;
  assert.equal(c.kind, 'cobranza');
  assert.match(c.text, /Condusef/);
});

test('formulario con campos null (como los manda la puerta Spring) cuenta como ausentes', async () => {
  const { obtenido } = await comparar('nulos', { messages: null, image: null, form: { kind: 'cobranza' } });
  assert.equal(obtenido.body.kind, 'cobranza');
});

// ---------- validación ----------

const INVALIDOS = [
  ['vacío', {}],
  ['sin cuerpo', undefined],
  ['arreglo', []],
  ['texto', 'hola'],
  ['todo null', { messages: null, image: null, form: null }],
  ['formulario sin campos', { form: { kind: 'tienda' } }],
  ['tipo de formulario inválido', { form: { kind: 'otra' } }],
  ['préstamo incompleto', { form: { kind: 'prestamo', lenderName: 'X' } }],
  ['importe no decimal', { form: { ...tienda, cashPrice: '12abc' } }],
  ['pagos no entero', { form: { ...tienda, numberOfPayments: 1.5 } }],
  ['11 mensajes', { messages: Array.from({ length: 11 }, () => ({ text: 'x' })) }],
  ['mensaje largo', { messages: [{ text: 'x'.repeat(2001) }] }],
  ['mensaje vacío', { messages: [{ text: '   ' }] }],
  ['imagen gif', { image: { mediaType: 'image/gif', dataBase64: 'aA==' } }],
  ['imagen base64 mala', { image: { mediaType: 'image/png', dataBase64: '***' } }],
  ['imagen base64 no canónica', { image: { mediaType: 'image/png', dataBase64: 'aB==' } }],
  ['imagen de más de 4 MiB', { image: { mediaType: 'image/png', dataBase64: 'A'.repeat(4 * 1024 * 1024 * 4 / 3 + 8) } }],
];
for (const [nombre, body] of INVALIDOS) {
  test(`validación: ${nombre} da 400 igual que /advise y no llama al LLM`, async () => {
    const { obtenido, esperado } = await comparar(nombre, body);
    assert.equal(obtenido.status, 400);
    assert.equal(esperado.status, 400);
    assert.equal(obtenido.body.error.code, 'validation_failed');
    assert.equal(obtenido.body.error.message, 'Revisa los datos enviados.');
    assert.ok(Array.isArray(obtenido.body.error.fields) && obtenido.body.error.fields.length > 0);
    assert.deepEqual(obtenido.ejecutados, ['Validar']);
  });
}

// ---------- texto e imagen con LLM simulado ----------

test('texto: extracción del modelo y redacción válida (misma respuesta y mismas peticiones)', async () => {
  const { obtenido } = await comparar('texto', { messages: [{ text: 'TV a $149 semanales por 104 semanas, contado $7,999' }] }, { llm: modelo({ extraccion: extraccionTienda }) });
  assert.equal(obtenido.body.action, 'answer');
  assert.equal(obtenido.body.kind, 'tienda');
  assert.equal(obtenido.body.semaphore, 'red');
  assert.match(obtenido.body.text, /\$15,496/);
  assert.equal(obtenido.peticiones.length, 2);
});

test('texto con varios mensajes y préstamo del modelo', async () => {
  await comparar('préstamo', { messages: [{ text: 'Me ofrecen 3000' }, { text: 'Me depositan 2100 y pago 3600 en 7 días; piden mis contactos' }] }, { llm: modelo({ extraccion: extraccionPrestamo }) });
});

test('imagen: la petición lleva la imagen en base64 solo como contenido de usuario', async () => {
  const body = { messages: [{ text: 'TEXT_MARKER' }], image: { mediaType: 'image/png', dataBase64: 'aW1hZ2U=' } };
  const { obtenido } = await comparar('imagen', body, { llm: modelo({ extraccion: extraccionTienda }) });
  const p = obtenido.peticiones[0].requestBody;
  assert.equal(p.model, 'claude-haiku-5-5');
  assert.equal(p.max_tokens, 1800);
  assert.ok(p.messages[0].content.some((x) => x.type === 'image' && x.source.data === 'aW1hZ2U=' && x.source.media_type === 'image/png'));
  assert.ok(p.messages[0].content.some((x) => x.text === 'TEXT_MARKER'));
  assert.ok(!JSON.stringify(p.system).includes('TEXT_MARKER'));
  assert.equal(obtenido.peticiones[1].requestBody.max_tokens, 1200);
});

test('solo imagen (sin texto)', async () => {
  await comparar('solo imagen', { image: { mediaType: 'image/jpeg', dataBase64: 'aW1hZ2U=' } }, { llm: modelo({ extraccion: extraccionTienda }) });
});

test('redacción inválida cae a la plantilla sin advertencia', async () => {
  const { obtenido } = await comparar('redacción inventada', { messages: [{ text: 'x' }] }, { llm: modelo({ extraccion: extraccionTienda, redaccion: () => textoAnthropic('redacción inventada') }) });
  assert.match(obtenido.body.text, /\$15,496/);
  assert.deepEqual(obtenido.body.warnings.filter((w) => !w.startsWith('cetes_respaldo')), []);
});

for (const [nombre, redaccion] of [
  ['lanza', () => { throw new Error('PRIVATE_PROVIDER_BODY'); }],
  ['responde 500', () => ({ __http: { status: 500 } })],
  ['responde vacío', () => ({ content: [] })],
  ['sin texto', () => ({ content: [{ type: 'text', text: '  ' }] })],
]) {
  test(`redacción que ${nombre}: plantilla con advertencia llm_error`, async () => {
    const { obtenido } = await comparar(`redacción ${nombre}`, { messages: [{ text: 'x' }] }, { llm: modelo({ extraccion: extraccionTienda, redaccion }) });
    assert.match(obtenido.body.text, /\$15,496/);
    assert.deepEqual(obtenido.body.warnings.filter((w) => !w.startsWith('cetes_respaldo')), ['llm_error']);
    assert.ok(!JSON.stringify(obtenido).includes('PRIVATE_PROVIDER_BODY'));
  });
}

for (const [nombre, extraccion] of [
  ['lanza', () => { throw new Error('PRIVATE_PROVIDER_BODY'); }],
  ['responde 500', () => ({ __http: { status: 500 } })],
  ['devuelve JSON roto', () => textoAnthropic('{')],
  ['devuelve texto con cercas de código', () => textoAnthropic('```json\n{}\n```')],
  ['devuelve null', () => textoAnthropic('null')],
  ['devuelve contenido vacío', () => ({ content: [] })],
]) {
  test(`extracción que ${nombre}: clarify con llm_error y sin detalles del proveedor`, async () => {
    const { obtenido } = await comparar(`extracción ${nombre}`, { messages: [{ text: 'x' }] }, { llm: modelo({ extraccion }) });
    assert.equal(obtenido.status, 200);
    assert.equal(obtenido.body.action, 'clarify');
    assert.deepEqual(obtenido.body.warnings, ['llm_error']);
    assert.ok(!JSON.stringify(obtenido).includes('PRIVATE_PROVIDER_BODY'));
  });
}

for (const [nombre, extraccion] of [
  ['desconocido', { tipo_entrada: 'desconocido', confianza_extraccion: 0.9, producto: {}, credito: {}, senales_riesgo: {}, datos_faltantes: [] }],
  ['cobranza', { tipo_entrada: 'cobranza', confianza_extraccion: 0.9, producto: {}, credito: {}, senales_riesgo: {}, datos_faltantes: [] }],
  ['confianza baja', { ...extraccionTienda, confianza_extraccion: 0.3 }],
  ['faltan datos', { ...extraccionTienda, credito: { ...extraccionTienda.credito, abono: null } }],
  ['no es objeto del esquema', 'hola'],
  ['arreglo', []],
]) {
  test(`extracción ${nombre}: misma respuesta que /advise (aclaración o plantilla, sin redacción)`, async () => {
    const { obtenido } = await comparar(nombre, { messages: [{ text: 'x' }] }, { llm: modelo({ extraccion }) });
    assert.equal(obtenido.status, 200);
    assert.equal(obtenido.peticiones.length, 1);
  });
}

// ---------- sin clave / sin modelo ----------

test('texto sin clave: pide el formulario con llm_not_configured, igual que /advise sin ANTHROPIC_API_KEY', async () => {
  const { obtenido } = await comparar('sin clave texto', { messages: [{ text: 'oferta' }] }, { conClave: false });
  assert.equal(obtenido.body.action, 'clarify');
  assert.equal(obtenido.body.semaphore, null);
  assert.equal(obtenido.body.kind, 'unknown');
  assert.deepEqual(obtenido.body.warnings, ['llm_not_configured']);
  assert.match(obtenido.body.text, /formulario guiado/);
});

test('imagen sin clave: igual que texto sin clave', async () => {
  const { obtenido } = await comparar('sin clave imagen', { image: { mediaType: 'image/webp', dataBase64: 'aW1hZ2U=' } }, { conClave: false });
  assert.deepEqual(obtenido.body.warnings, ['llm_not_configured']);
});

test('credencial inválida: 401, 403, authentication_error o credencial ausente se tratan como «sin modelo»', async () => {
  const cuerpo = { messages: [{ text: 'x' }] };
  for (const respuesta of [
    { __http: { status: 401 } },
    { __http: { status: 403 } },
    { type: 'error', error: { type: 'authentication_error', message: 'invalid x-api-key' } },
    { error: { message: 'Credentials not found', name: 'NodeOperationError' } },
  ]) {
    const r = await ejecutarCadena({ body: cuerpo, llm: async () => respuesta });
    assert.deepEqual(r.body.warnings, ['llm_not_configured'], JSON.stringify(respuesta));
  }
});

test('un error de red o un 429 no se confunde con falta de clave: es llm_error', async () => {
  for (const llm of [async () => { throw new Error('ECONNREFUSED'); }, async () => ({ __http: { status: 429 } }), async () => ({ __http: { status: 529 } })]) {
    const r = await ejecutarCadena({ body: { messages: [{ text: 'x' }] }, llm });
    assert.deepEqual(r.body.warnings, ['llm_error']);
  }
});

// ---------- CETES ----------

test('tienda con CETES de Banxico (serie SF282 renombrada) da lo mismo que /advise con BANXICO_TOKEN', async () => {
  const { obtenido } = await comparar('cetes ok', { messages: [{ text: 'x' }] }, { llm: modelo({ extraccion: extraccionTienda }), cetes: async () => CETES_OK });
  assert.ok(obtenido.ejecutados.includes('Leer CETES'));
  assert.ok(!obtenido.body.warnings.some((w) => w.startsWith('cetes_respaldo')));
  assert.match(obtenido.body.text, /03\/12\/2026/);
});

test('CETES que falla: respaldo con advertencia, igual que /advise', async () => {
  const { obtenido } = await comparar('cetes falla', { messages: [{ text: 'x' }] }, { llm: modelo({ extraccion: extraccionTienda }), cetes: async () => { throw new Error('offline'); } });
  assert.ok(obtenido.body.warnings.some((w) => w.startsWith('cetes_respaldo:')));
});

test('sin nodo de CETES (sin token de Banxico) se usa el respaldo, igual que /advise sin BANXICO_TOKEN', async () => {
  const { obtenido } = await comparar('sin cetes', { messages: [{ text: 'x' }] }, { llm: modelo({ extraccion: extraccionTienda }) });
  assert.ok(!obtenido.ejecutados.includes('Leer CETES'));
  assert.ok(obtenido.body.warnings.some((w) => w.startsWith('cetes_respaldo:')));
});

test('el formulario de tienda también consulta CETES si el workflow lo tiene', async () => {
  const body = { form: tienda };
  const esperado = await conApp(body, { llm: modelo({ extraccion: {} }), cetes: async () => CETES_OK });
  const obtenido = await ejecutarCadena({ body, cetes: async () => CETES_OK });
  assert.deepEqual({ status: obtenido.status, body: obtenido.body }, { status: esperado.status, body: esperado.body });
  assert.ok(obtenido.ejecutados.includes('Leer CETES'));
});

test('un préstamo no consulta CETES', async () => {
  const r = await ejecutarCadena({ body: { form: prestamo }, cetes: async () => { throw new Error('no debía llamarse'); } });
  assert.ok(!r.ejecutados.includes('Leer CETES'));
});

// ---------- privacidad ----------

test('privacidad: el único registro lleva fecha, tipo, semáforo y estado SIPRES; nada del texto, la imagen ni el modelo', async () => {
  const body = { messages: [{ text: 'SECRET_TEXT_XYZ' }], image: { mediaType: 'image/png', dataBase64: 'U0VDUkVUX0lNQUdFX1hZWg==' } };
  const extraccion = { ...extraccionTienda, producto: { descripcion: 'SECRET_TEXT_XYZ', precio_contado: 7999, tienda: null } };
  const r = await ejecutarCadena({ body, llm: modelo({ extraccion, redaccion: () => textoAnthropic('SECRET_TEXT_XYZ') }) });
  assert.equal(r.logs.length, 1);
  assert.deepEqual(Object.keys(JSON.parse(r.logs[0])).sort(), ['estado_sipres', 'fecha', 'semaforo', 'tipo_entrada']);
  assert.ok(!r.logs.join('').includes('SECRET_TEXT_XYZ'));
  assert.ok(!r.logs.join('').includes('U0VDUkVUX0lNQUdFX1hZWg=='));
  assert.equal(r.logs.length, 1);
});
