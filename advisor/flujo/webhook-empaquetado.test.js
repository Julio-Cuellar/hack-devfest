'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { construirWebhook, SALIDA_WEBHOOK, SALIDA } = require('../scripts/empaquetar');
const { correrNodo, ejecutarCadena, NODOS } = require('./ejecutor-n8n');

const codigos = construirWebhook();
const ARCHIVOS = Object.values(NODOS);

test('la variante webhook genera exactamente los siete nodos documentados', () => {
  assert.deepEqual(Object.keys(codigos).sort(), [...ARCHIVOS].sort());
  assert.equal(ARCHIVOS.length, 7);
});

test('los archivos de n8n/nodos/webhook están al día (si fallan: node scripts/empaquetar.js)', () => {
  for (const [archivo, esperado] of Object.entries(codigos)) {
    const ruta = path.join(SALIDA_WEBHOOK, archivo);
    assert.ok(fs.existsSync(ruta), `falta ${ruta}: corre node scripts/empaquetar.js`);
    assert.equal(fs.readFileSync(ruta, 'utf8'), esperado, `${archivo} está desactualizado: corre node scripts/empaquetar.js`);
  }
  const sobrantes = fs.readdirSync(SALIDA_WEBHOOK).filter((f) => !(f in codigos));
  assert.deepEqual(sobrantes, [], 'hay archivos que el empaquetador no genera');
});

test('el README lista los siete nodos con su archivo y su nombre exacto', () => {
  const readme = fs.readFileSync(path.join(SALIDA, 'README.md'), 'utf8');
  for (const [nombre, archivo] of Object.entries(NODOS)) {
    assert.ok(readme.includes('`' + nombre + '`'), `el README no menciona el nodo ${nombre}`);
    assert.ok(readme.includes('`webhook/' + archivo + '`'), `el README no menciona webhook/${archivo}`);
  }
});

test('cada nodo trae la cabecera de generado y no usa require fuera de las envolturas con __require', () => {
  for (const [archivo, codigo] of Object.entries(codigos)) {
    assert.ok(codigo.startsWith('// GENERADO por scripts/empaquetar.js'), archivo);
    // El único `require(` permitido está dentro de módulos envueltos con __require (los que importan a otros).
    const sinEnvolturas = codigo.replace(/__modulos\["[\w-]+"\] = \(\(require\) => \{[\s\S]*?\n\}\)\(__require\);/g, '');
    assert.ok(!/\brequire\(/.test(sinEnvolturas), `${archivo} usa require fuera de las envolturas`);
  }
});

test('ningún nodo contiene claves, llama a la red ni escribe algo distinto del registro anónimo', () => {
  for (const [archivo, codigo] of Object.entries(codigos)) {
    assert.ok(!/sk-ant|ANTHROPIC_API_KEY|Clave API/.test(codigo), `${archivo} menciona una clave`);
    assert.ok(!/\bfetch\(|XMLHttpRequest|node:http|\$helpers|httpRequest/.test(codigo), `${archivo} llama a la red`);
    const logs = codigo.match(/console\.\w+\(.*\)/g) || [];
    for (const l of logs) assert.equal(l, 'console.log(JSON.stringify(salida.log))', `${archivo}: registro no permitido`);
  }
  assert.match(codigos['armar-respuesta.js'], /console\.log\(JSON\.stringify\(salida\.log\)\)/);
});

test('los prompts incrustados son los de los .md y la tabla SIPRES la de config/', () => {
  const sysExt = codigos['preparar-extraccion.js'];
  const sysRed = codigos['preparar-redaccion.js'];
  assert.ok(sysExt.includes('Eres un extractor de datos financieros.'));
  assert.ok(sysRed.includes('Eres \\"Cuentas Claras\\"'));
  const tabla = require('../config/sipres-tabla.json');
  assert.ok(codigos['procesar.js'].includes(JSON.stringify(tabla, null, 2)));
});

test('cada nodo corre sin lanzar con entradas basura o sin nodos previos y devuelve un solo ítem', async () => {
  const entradas = [undefined, null, {}, 'texto', 5, [], { body: 5 }, { error: { message: 'x' } }];
  for (const [archivo, codigo] of Object.entries(codigos)) {
    for (const entrada of entradas) {
      const logs = [];
      const r = await correrNodo(codigo, { entrada, nodos: {}, logs });
      assert.ok(Array.isArray(r) && r.length === 1, `${archivo} con ${JSON.stringify(entrada)}`);
      assert.equal(typeof r[0].json, 'object', archivo);
      assert.ok(logs.every((l) => !l.includes('texto')), `${archivo} escribió la entrada en el registro`);
    }
  }
});

test('Validar con un ítem real del Webhook y con entrada ausente', async () => {
  const ok = await correrNodo(codigos['validar.js'], { entrada: { headers: {}, params: {}, query: {}, body: { form: { kind: 'cobranza' } } } });
  assert.deepEqual([ok[0].json.ok, ok[0].json.ruta], [true, 'formulario']);
  const mal = await correrNodo(codigos['validar.js'], { entrada: undefined });
  assert.deepEqual([mal[0].json.ok, mal[0].json.status, mal[0].json.body.error.fields[0].field], [false, 400, 'body']);
});

test('el modelo sale de $env.ADVISOR_MODEL si existe, y n8n puede bloquear $env sin romper nada', async () => {
  const nodos = { Validar: { json: { solicitud: { messages: [{ text: 'hola' }] } } } };
  const modelo = async (env) => (await correrNodo(codigos['preparar-extraccion.js'], { entrada: {}, nodos, env }))[0].json.requestBody.model;
  assert.equal(await modelo(undefined), 'claude-haiku-5-5');
  assert.equal(await modelo({ ADVISOR_MODEL: 'otro-modelo' }), 'otro-modelo');
  assert.equal(await modelo({ ADVISOR_MODEL: '' }), 'claude-haiku-5-5');
  assert.equal(await modelo(() => { throw new Error('access to env vars denied'); }), 'claude-haiku-5-5');
  const nodosRed = { Procesar: { json: { resultado: { ctx: { color: 'rojo' } } } } };
  const red = (await correrNodo(codigos['preparar-redaccion.js'], { entrada: {}, nodos: nodosRed, env: { ADVISOR_MODEL: 'm2' } }))[0].json.requestBody;
  assert.deepEqual([red.model, red.max_tokens], ['m2', 1200]);
});

test('la cadena no depende de los nombres de los nodos HTTP ni de IF: solo de los nombres documentados', async () => {
  const r = await ejecutarCadena({ body: { form: { kind: 'cobranza' } } });
  assert.deepEqual(r.ejecutados, ['Validar', 'Preparar extracción', 'Leer extracción', 'Procesar', 'Armar respuesta']);
  const t = await ejecutarCadena({ body: { messages: [{ text: 'x' }] }, llm: async () => { throw new Error('x'); } });
  assert.deepEqual(t.ejecutados, ['Validar', 'Preparar extracción', 'Leer extracción', 'Procesar', 'Armar respuesta']);
});

test('los nodos tienen un tamaño razonable para pegarse en n8n', () => {
  for (const [archivo, codigo] of Object.entries(codigos)) assert.ok(codigo.length < 120000, `${archivo}: ${codigo.length} caracteres`);
});
