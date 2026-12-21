'use strict';

const {test, before} = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const {getAuth} = require('firebase-admin/auth');
const {getFirestore} = require('firebase-admin/firestore');
const api = require('../core');

const enabled = Boolean(process.env.FIRESTORE_EMULATOR_HOST);
let db;

function response() {
  return {
    statusCode: 200, body: null,
    setHeader() {},
    status(code) { this.statusCode = code; return this; },
    json(body) { this.body = body; return this; },
    end() { return this; },
  };
}

async function call(handler, uid, body) {
  const res = response();
  await handler({method: 'POST', headers: {authorization: `Bearer ${uid}`}, body}, res);
  return res;
}

before(async () => {
  if (!enabled) return;
  db = getFirestore();
  const auth = getAuth();
  auth.verifyIdToken = async (uid) => ({uid});
  auth.getUser = async (uid) => ({uid, email: `${uid}@example.com`});
  for (const [uid, role] of [['customer-test', 'customer'], ['admin-test', 'admin']]) {
    await db.collection('users').doc(uid).set({
      role, emailVerified: true, staffApproved: role === 'admin',
    });
  }
});

function payload(productId, requestId) {
  return {
    requestId, userName: 'Người mua', userPhone: '0900000000',
    shippingAddress: 'Đà Nẵng', deliveryPartner: 'Giao hàng thử nghiệm',
    paymentMethod: 'vietqr',
    items: [{productId, quantity: 1, price: 1}], totalAmount: 1,
  };
}

test('server owns pricing and an idempotent request deducts stock once', {skip: !enabled}, async () => {
  const productId = `price-${crypto.randomUUID()}`;
  await db.collection('products').doc(productId).set({
    id: productId, name: 'Cà chua', imageUrl: '', unit: 'kg', price: 180000, stockQuantity: 2,
  });
  const body = payload(productId, crypto.randomUUID());
  const first = await call(api.createOrder, 'customer-test', body);
  assert.equal(first.statusCode, 200);
  assert.equal(first.body.order.totalAmount, 180000);
  assert.equal(first.body.order.finalAmount, 205000);
  assert.equal(first.body.order.isPaid, false);
  assert.equal(first.body.order.deliveryTrackingCode, '');
  const retry = await call(api.createOrder, 'customer-test', body);
  assert.equal(retry.body.order.id, first.body.order.id);
  assert.equal((await db.collection('products').doc(productId).get()).data().stockQuantity, 1);
  const cancelled = await call(api.cancelOrder, 'customer-test', {orderId: first.body.order.id});
  assert.equal(cancelled.statusCode, 200);
  assert.equal((await db.collection('products').doc(productId).get()).data().stockQuantity, 2);
  assert.equal((await call(api.cancelOrder, 'customer-test', {orderId: first.body.order.id})).statusCode, 409);
});

test('concurrent checkouts cannot make stock negative', {skip: !enabled}, async () => {
  const productId = `race-${crypto.randomUUID()}`;
  await db.collection('products').doc(productId).set({
    id: productId, name: 'Rau', imageUrl: '', unit: 'kg', price: 50000, stockQuantity: 1,
  });
  const results = await Promise.all([
    call(api.createOrder, 'customer-test', payload(productId, crypto.randomUUID())),
    call(api.createOrder, 'customer-test', payload(productId, crypto.randomUUID())),
  ]);
  assert.deepEqual(results.map((result) => result.statusCode).sort(), [200, 409]);
  assert.equal((await db.collection('products').doc(productId).get()).data().stockQuantity, 0);
});

test('only admin confirmation marks VietQR paid and a bank reference is unique', {skip: !enabled}, async () => {
  const bankReference = `BANK-REF-${crypto.randomUUID()}`;
  const productId = `pay-${crypto.randomUUID()}`;
  await db.collection('products').doc(productId).set({
    id: productId, name: 'Bí', imageUrl: '', unit: 'kg', price: 100000, stockQuantity: 2,
  });
  const first = await call(api.createOrder, 'customer-test', payload(productId, crypto.randomUUID()));
  const second = await call(api.createOrder, 'customer-test', payload(productId, crypto.randomUUID()));
  assert.equal((await call(api.confirmPayment, 'customer-test',
    {orderId: first.body.order.id, bankReference})).statusCode, 403);
  const confirmed = await call(api.confirmPayment, 'admin-test',
    {orderId: first.body.order.id, bankReference});
  assert.equal(confirmed.statusCode, 200);
  assert.equal(confirmed.body.order.isPaid, true);
  assert.equal((await call(api.confirmPayment, 'admin-test',
    {orderId: second.body.order.id, bankReference})).statusCode, 409);
});

test('only an approved admin can change another user access', {skip: !enabled}, async () => {
  const targetUid = `target-${crypto.randomUUID()}`;
  await db.collection('users').doc(targetUid).set({
    role: 'customer', emailVerified: true, accessDisabled: false,
  });
  assert.equal((await call(api.manageUser, 'customer-test', {
    targetUid, action: 'setRole', role: 'supplier',
  })).statusCode, 403);
  assert.equal((await call(api.manageUser, 'admin-test', {
    targetUid: 'admin-test', action: 'setDisabled', disabled: true,
  })).statusCode, 400);
  const promoted = await call(api.manageUser, 'admin-test', {
    targetUid, action: 'setRole', role: 'supplier',
  });
  assert.equal(promoted.statusCode, 200);
  assert.equal(promoted.body.user.staffApproved, true);
  const disabled = await call(api.manageUser, 'admin-test', {
    targetUid, action: 'setDisabled', disabled: true,
  });
  assert.equal(disabled.statusCode, 200);
  assert.equal((await db.collection('users').doc(targetUid).get()).data().accessDisabled, true);
});
