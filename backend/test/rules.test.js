'use strict';

const {readFileSync} = require('node:fs');
const path = require('node:path');
const {before, beforeEach, after, test} = require('node:test');
const {initializeTestEnvironment, assertFails, assertSucceeds} =
  require('@firebase/rules-unit-testing');
const {doc, collection, setDoc, getDoc, getDocs, query, where, orderBy, updateDoc} =
  require('firebase/firestore');
const {ref, uploadBytes} = require('firebase/storage');

let env;
const enabled = Boolean(process.env.FIRESTORE_EMULATOR_HOST);
const storageEnabled = Boolean(process.env.FIREBASE_STORAGE_EMULATOR_HOST);

before(async () => {
  if (!enabled) return;
  const [host, port] = process.env.FIRESTORE_EMULATOR_HOST.split(':');
  const [storageHost, storagePort] = storageEnabled
    ? process.env.FIREBASE_STORAGE_EMULATOR_HOST.split(':') : [];
  env = await initializeTestEnvironment({
    projectId: 'demo-freshfarm',
    firestore: {
      host, port: Number(port),
      rules: readFileSync(path.join(__dirname, '../../firestore.rules'), 'utf8'),
    },
    ...(storageEnabled ? {storage: {
      host: storageHost, port: Number(storagePort),
      rules: readFileSync(path.join(__dirname, '../../storage.rules'), 'utf8'),
    }} : {}),
  });
});

beforeEach(async () => {
  if (!enabled) return;
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    for (const [uid, role] of [
      ['customer-a', 'customer'], ['customer-b', 'customer'],
      ['supplier-a', 'supplier'], ['farmer-a', 'farmer'], ['admin-a', 'admin'],
    ]) {
      await setDoc(doc(db, 'users', uid), {
        role, emailVerified: true,
        staffApproved: role === 'supplier' || role === 'admin',
      });
    }
    await setDoc(doc(db, 'users', 'supplier-unapproved'),
      {role: 'supplier', emailVerified: true, staffApproved: false});
    await setDoc(doc(db, 'users', 'customer-disabled'),
      {role: 'customer', emailVerified: true, accessDisabled: true});
    await setDoc(doc(db, 'products', 'p1'), {id: 'p1', price: 100000, stockQuantity: 3});
    await setDoc(doc(db, 'orders', 'o1'), {id: 'o1', userId: 'customer-a', status: 'pending'});
  });
});

after(async () => { if (env) await env.cleanup(); });

test('only the order owner or staff can read an order', {skip: !enabled}, async () => {
  const owner = env.authenticatedContext('customer-a').firestore();
  const stranger = env.authenticatedContext('customer-b').firestore();
  const supplier = env.authenticatedContext('supplier-a').firestore();
  const anonymous = env.unauthenticatedContext().firestore();
  await assertSucceeds(getDoc(doc(owner, 'orders', 'o1')));
  await assertSucceeds(getDocs(query(collection(owner, 'orders'), where('userId', '==', 'customer-a'))));
  await assertSucceeds(getDoc(doc(supplier, 'orders', 'o1')));
  await assertFails(getDoc(doc(stranger, 'orders', 'o1')));
  await assertFails(getDocs(collection(owner, 'orders')));
  await assertFails(getDoc(doc(anonymous, 'orders', 'o1')));
});

test('only an approved admin can list user profiles', {skip: !enabled}, async () => {
  const admin = env.authenticatedContext('admin-a').firestore();
  const customer = env.authenticatedContext('customer-a').firestore();
  await assertSucceeds(getDocs(collection(admin, 'users')));
  await assertFails(getDocs(collection(customer, 'users')));
  await assertSucceeds(getDoc(doc(customer, 'users', 'customer-a')));
});

test('clients cannot forge orders or change prices', {skip: !enabled}, async () => {
  const customer = env.authenticatedContext('customer-a').firestore();
  const supplier = env.authenticatedContext('supplier-a').firestore();
  const admin = env.authenticatedContext('admin-a').firestore();
  await assertFails(setDoc(doc(customer, 'orders', 'forged'), {userId: 'customer-a'}));
  await assertFails(updateDoc(doc(supplier, 'products', 'p1'), {price: 1}));
  await assertSucceeds(updateDoc(doc(supplier, 'products', 'p1'), {stockQuantity: 5}));
  await assertSucceeds(setDoc(doc(admin, 'products', 'p2'), {id: 'p2', price: 20000, stockQuantity: 1}));
});

test('a self-registered supplier cannot use staff permissions', {skip: !enabled}, async () => {
  const supplier = env.authenticatedContext('supplier-unapproved').firestore();
  await assertFails(getDoc(doc(supplier, 'orders', 'o1')));
  await assertFails(updateDoc(doc(supplier, 'products', 'p1'), {stockQuantity: 4}));
  if (storageEnabled) {
    const storage = env.authenticatedContext('supplier-unapproved').storage();
    await assertFails(uploadBytes(ref(storage, 'products/blocked-unapproved.jpg'),
      new Uint8Array([0xff, 0xd8, 0xff, 0xd9]), {contentType: 'image/jpeg'}));
  }
});

test('a disabled customer cannot read orders or send chat messages', {skip: !enabled}, async () => {
  const disabled = env.authenticatedContext('customer-disabled').firestore();
  await assertFails(getDocs(query(collection(disabled, 'orders'), where('userId', '==', 'customer-disabled'))));
  await assertFails(setDoc(doc(disabled, 'chats', 'o1', 'messages', 'm-disabled'),
    {text: 'Xin chào', sender: 'customer', createdAt: new Date()}));
});

test('a farmer can create only a batch owned by that farmer', {skip: !enabled}, async () => {
  const farmer = env.authenticatedContext('farmer-a').firestore();
  const customer = env.authenticatedContext('customer-a').firestore();
  await assertSucceeds(setDoc(doc(farmer, 'batches', 'b1'), {id: 'b1', createdBy: 'farmer-a'}));
  await assertFails(setDoc(doc(farmer, 'batches', 'b2'), {id: 'b2', createdBy: 'customer-a'}));
  await assertFails(updateDoc(doc(customer, 'batches', 'b1'), {id: 'changed'}));
});

test('a farmer can add a product only for their own farm', {skip: !enabled}, async () => {
  const farmer = env.authenticatedContext('farmer-a').firestore();
  const customer = env.authenticatedContext('customer-a').firestore();
  const product = {id: 'new-produce', name: 'Xoài mới', price: 30000,
    stockQuantity: 20, createdBy: 'farmer-a', farmId: 'farmer-a'};
  await assertSucceeds(setDoc(doc(farmer, 'products', 'new-produce'), product));
  await assertFails(setDoc(doc(farmer, 'products', 'other-farm'),
    {...product, id: 'other-farm', farmId: 'customer-a'}));
  await assertFails(setDoc(doc(customer, 'products', 'customer-product'),
    {...product, id: 'customer-product', createdBy: 'customer-a', farmId: 'customer-a'}));
});

test('chat messages are visible only to the order participants', {skip: !enabled}, async () => {
  const owner = env.authenticatedContext('customer-a').firestore();
  const stranger = env.authenticatedContext('customer-b').firestore();
  const supplier = env.authenticatedContext('supplier-a').firestore();
  const message = doc(owner, 'chats', 'o1', 'messages', 'm1');
  await assertSucceeds(setDoc(message, {text: 'Xin chào', sender: 'customer', createdAt: new Date()}));
  await assertSucceeds(getDocs(query(collection(owner, 'chats', 'o1', 'messages'), orderBy('createdAt'))));
  await assertSucceeds(getDoc(doc(supplier, 'chats', 'o1', 'messages', 'm1')));
  await assertSucceeds(getDocs(query(collection(supplier, 'chats', 'o1', 'messages'), orderBy('createdAt'))));
  await assertSucceeds(setDoc(doc(supplier, 'chats', 'o1', 'messages', 'm-reply'),
    {text: 'Tôi có thể hỗ trợ', sender: 'supplier', createdAt: new Date()}));
  await assertFails(setDoc(doc(owner, 'chats', 'o1', 'messages', 'm-spoof'),
    {text: 'Giả danh', sender: 'supplier', createdAt: new Date()}));
  await assertFails(getDoc(doc(stranger, 'chats', 'o1', 'messages', 'm1')));
  await assertFails(setDoc(doc(stranger, 'chats', 'o1', 'messages', 'm2'),
    {text: 'Xem trộm', sender: 'customer', createdAt: new Date()}));
});

test('only admin uploads product images and farmers upload to their own batch path',
  {skip: !enabled || !storageEnabled}, async () => {
    const customer = env.authenticatedContext('customer-a').storage();
    const supplier = env.authenticatedContext('supplier-a').storage();
    const admin = env.authenticatedContext('admin-a').storage();
    const farmer = env.authenticatedContext('farmer-a').storage();
    const bytes = new Uint8Array([0xff, 0xd8, 0xff, 0xd9]);
    const metadata = {contentType: 'image/jpeg'};
    await assertFails(uploadBytes(ref(customer, 'products/blocked.jpg'), bytes, metadata));
    await assertFails(uploadBytes(ref(supplier, 'products/blocked-supplier.jpg'), bytes, metadata));
    await assertSucceeds(uploadBytes(ref(admin, 'products/allowed.jpg'), bytes, metadata));
    await assertSucceeds(uploadBytes(ref(farmer, 'batches/farmer-a/allowed.jpg'), bytes, metadata));
    await assertFails(uploadBytes(ref(farmer, 'batches/customer-a/blocked.jpg'), bytes, metadata));
  });
