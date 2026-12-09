'use strict';
const http = require('node:http');
const { createApp } = require('./app');
const MAX_BODY_BYTES = 8 * 1024 * 1024;

async function processRequest({ method, url, rawBody }, app) {
  if (rawBody.length > MAX_BODY_BYTES) return { status: 413, body: { error: { code: 'validation_failed', message: 'El cuerpo supera 8 MiB.' } } };
  let body;
  if (rawBody.length) {
    try { body = JSON.parse(rawBody.toString('utf8')); }
    catch { return { status: 400, body: { error: { code: 'validation_failed', message: 'El cuerpo debe ser JSON válido.' } } }; }
  }
  try { return await app.handle({ method, url, body }); }
  catch { return { status: 500, body: { error: { code: 'internal_error', message: 'Error interno del asesor.' } } }; }
}
function createServer(app = createApp()) {
  return http.createServer((req, res) => {
    let size = 0, tooLarge = false;
    const chunks = [];
    req.on('data', chunk => {
      size += chunk.length;
      if (size > MAX_BODY_BYTES) { tooLarge = true; chunks.length = 0; }
      else if (!tooLarge) chunks.push(chunk);
    });
    req.on('end', async () => {
      const result = await processRequest({ method: req.method, url: req.url, rawBody: tooLarge ? Buffer.alloc(MAX_BODY_BYTES + 1) : Buffer.concat(chunks) }, app);
      res.writeHead(result.status, { 'content-type': 'application/json; charset=utf-8' });
      res.end(JSON.stringify(result.body));
    });
  });
}
if (require.main === module) createServer().listen(Number(process.env.PORT) || 8091, '127.0.0.1');
module.exports = { createServer, processRequest, MAX_BODY_BYTES };
