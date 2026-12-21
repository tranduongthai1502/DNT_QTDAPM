'use strict';

const {test} = require('node:test');
const assert = require('node:assert/strict');
const traceBatch = require('../api/traceBatch');
const {getFirestore} = require('firebase-admin/firestore');

function response() {
  return {
    statusCode: 200,
    headers: {},
    setHeader(name, value) { this.headers[name] = value; return this; },
    status(code) { this.statusCode = code; return this; },
    send(body) { this.body = body; return this; },
  };
}

test('public trace page rejects unsafe batch IDs', async () => {
  const res = response();
  await traceBatch({method: 'GET', query: {code: '<script>'}}, res);
  assert.equal(res.statusCode, 400);
  assert.match(res.body, /Mã QR không hợp lệ/);
  assert.match(res.headers['Content-Security-Policy'], /default-src 'none'/);
});

test('trace page escapes farmer supplied text', () => {
  assert.equal(traceBatch.escapeHtml('<img src=x onerror=alert(1)>'),
    '&lt;img src=x onerror=alert(1)&gt;');
});

test('public trace URL renders a saved batch',
  {skip: !process.env.FIRESTORE_EMULATOR_HOST}, async () => {
    const code = 'BATCH-TEST-01';
    const before = response();
    await traceBatch({method: 'GET', query: {code}}, before);
    assert.equal(before.statusCode, 404);
    await getFirestore().collection('batches').doc(code).set({
      productName: '<script>alert(1)</script>',
      farmName: 'Vườn thử nghiệm',
      certType: 'VietGAP',
      timeline: [{title: 'Thu hoạch', description: 'Đã ghi nhận'}],
    });
    const after = response();
    await traceBatch({method: 'GET', query: {code}}, after);
    assert.equal(after.statusCode, 200);
    assert.match(after.body, /Vườn thử nghiệm/);
    assert.match(after.body, /&lt;script&gt;alert\(1\)&lt;\/script&gt;/);
    assert.doesNotMatch(after.body, /<script>alert\(1\)<\/script>/);
  });
