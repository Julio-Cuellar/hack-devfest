'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { createApp } = require('./app');

test('una imagen válida de casi 4 MiB no lanza y se acepta', async () => {
  const dataBase64 = Buffer.alloc(4 * 1024 * 1024 - 3, 1).toString('base64');
  const r = await createApp({ env: {} }).handle({ method: 'POST', url: '/advise', body: { image: { mediaType: 'image/png', dataBase64 } } });
  assert.notEqual(r.status, 500);
  assert.notEqual(r.status, 400);
});

test('base64 con relleno inválido o caracteres ajenos se rechaza con 400', async () => {
  for (const dataBase64 of ['AAA', 'AA=A', 'AAAA====', 'AA*A']) {
    const r = await createApp({ env: {} }).handle({ method: 'POST', url: '/advise', body: { image: { mediaType: 'image/png', dataBase64 } } });
    assert.equal(r.status, 400, dataBase64);
  }
});
