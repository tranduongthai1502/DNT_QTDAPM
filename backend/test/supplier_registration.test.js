'use strict';

const {test} = require('node:test');
const assert = require('node:assert/strict');
const {getAuth} = require('firebase-admin/auth');
const {getFirestore} = require('firebase-admin/firestore');
const api = require('../core');

const enabled = Boolean(process.env.FIRESTORE_EMULATOR_HOST);

function response() {
  return {
    statusCode: 200, body: null,
    setHeader() {},
    status(code) { this.statusCode = code; return this; },
    json(body) { this.body = body; return this; },
    end() { return this; },
  };
}

async function call(uid, body) {
  const res = response();
  await api.sendRegistrationOtp({method: 'POST', headers: {authorization: `Bearer ${uid}`}, body}, res);
  return res;
}

test('supplier may apply but admin may not self-register', {skip: !enabled}, async () => {
  const auth = getAuth();
  auth.verifyIdToken = async (uid) => ({uid});
  auth.getUser = async (uid) => ({uid, email: `${uid}@example.com`});
  process.env.OTP_HMAC_KEY = 'test-key-at-least-thirty-two-characters-long';
  process.env.EMAILJS_SERVICE_ID = 'test';
  process.env.EMAILJS_TEMPLATE_ID = 'test';
  process.env.EMAILJS_PUBLIC_KEY = 'test';
  process.env.EMAILJS_PRIVATE_KEY = 'test';
  const originalFetch = global.fetch;
  global.fetch = async () => ({ok: true});
  try {
    const supplier = await call('supplier-applicant', {role: 'supplier', name: 'Kho vận'});
    assert.equal(supplier.statusCode, 200);
    const profile = (await getFirestore().collection('users').doc('supplier-applicant').get()).data();
    assert.equal(profile.role, 'supplier');
    assert.equal(profile.emailVerified, false);
    assert.equal(profile.staffApproved, false);
    const admin = await call('admin-applicant', {role: 'admin', name: 'Admin'});
    assert.equal(admin.statusCode, 400);
    assert.equal((await getFirestore().collection('users').doc('admin-applicant').get()).exists, false);
  } finally {
    global.fetch = originalFetch;
  }
});
