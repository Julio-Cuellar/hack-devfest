'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { createServer, processRequest, MAX_BODY_BYTES } = require('./server');

test('HTTP adapter parses JSON and dispatches without opening a socket', async () => {
  const app = { handle: async req => ({ status: 200, body: { method: req.method, url: req.url, body: req.body } }) };
  assert.deepEqual(await processRequest({ method: 'POST', url: '/advise', rawBody: Buffer.from('{"form":{"kind":"cobranza"}}') }, app), { status: 200, body: { method: 'POST', url: '/advise', body: { form: { kind: 'cobranza' } } } });
});
test('HTTP adapter rejects malformed JSON and bodies over 8 MiB', async () => {
  const app = { handle: async () => { throw Error('must not dispatch'); } };
  assert.equal((await processRequest({ method: 'POST', url: '/advise', rawBody: Buffer.from('{') }, app)).status, 400);
  assert.equal((await processRequest({ method: 'POST', url: '/advise', rawBody: Buffer.alloc(MAX_BODY_BYTES + 1) }, app)).status, 413);
});
test('HTTP listener streams a bounded request into the adapter', async () => {
  const httpServer = createServer({ handle: async req => ({ status: 200, body: { path: req.url } }) });
  const listener = httpServer.listeners('request')[0];
  const request = { method: 'GET', url: '/health', on(event, fn) { this['on_'+event] = fn; } };
  let status, payload;
  let finish;
  const complete = new Promise(resolve => { finish = resolve; });
  const response = { writeHead(code) { status = code; }, end(text) { payload = JSON.parse(text); finish(); } };
  listener(request, response); request.on_end(); await complete;
  assert.equal(status, 200); assert.deepEqual(payload, { path: '/health' });

  const largeReq = { method: 'POST', url: '/advise', on(event, fn) { this['on_'+event] = fn; } };
  const tooLarge = new Promise(resolve => { finish = resolve; });
  listener(largeReq, response); largeReq.on_data(Buffer.alloc(MAX_BODY_BYTES + 1)); largeReq.on_end(); await tooLarge;
  assert.equal(status, 413); assert.equal(payload.error.code, 'validation_failed');
});

test('an unexpected exception in the app becomes a JSON 500 instead of killing the process', async () => {
  const app = { handle: async () => { throw new TypeError('boom'); } };
  const r = await processRequest({ method: 'POST', url: '/advise', rawBody: Buffer.from('{}') }, app);
  assert.equal(r.status, 500);
  assert.equal(r.body.error.code, 'internal_error');
  assert.ok(!JSON.stringify(r.body).includes('boom'));
});
