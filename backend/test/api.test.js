'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const api = require('../core');

function response() {
  return {
    statusCode: 200,
    headers: {},
    body: null,
    ended: false,
    setHeader(name, value) { this.headers[name] = value; },
    status(code) { this.statusCode = code; return this; },
    json(body) { this.body = body; return this; },
    end() { this.ended = true; return this; },
  };
}

test('registration OTP requires a Firebase login token', async () => {
  const res = response();
  await api.sendRegistrationOtp({method: 'POST', headers: {}, body: {}}, res);
  assert.equal(res.statusCode, 401);
  assert.equal(res.body.message, 'Vui lòng đăng nhập lại.');
});

test('password reset rejects malformed email before querying users', async () => {
  const res = response();
  await api.sendResetOtp({method: 'POST', headers: {}, body: {email: 'invalid'}}, res);
  assert.equal(res.statusCode, 400);
  assert.equal(res.body.message, 'Địa chỉ email không hợp lệ.');
});

test('browser preflight does not require authentication', async () => {
  const res = response();
  await api.verifyRegistrationOtp({method: 'OPTIONS', headers: {}}, res);
  assert.equal(res.statusCode, 204);
  assert.equal(res.headers['Access-Control-Allow-Methods'], 'POST, OPTIONS');
  assert.equal(res.ended, true);
});
