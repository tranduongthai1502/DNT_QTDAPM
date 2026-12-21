'use strict';

const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const {initializeApp, cert} = require('firebase-admin/app');
const {getAuth} = require('firebase-admin/auth');
const {getFirestore} = require('firebase-admin/firestore');

const projectId = 'dnt-q-90cae';
const roles = [
  {role: 'customer', name: 'Khách hàng thử nghiệm'},
  {role: 'farmer', name: 'Nhà sản xuất thử nghiệm', farmName: 'Nông trại thử nghiệm'},
  {role: 'supplier', name: 'Nhà cung cấp thử nghiệm'},
  {role: 'admin', name: 'Quản trị viên thử nghiệm'},
];

function buildAccounts(runId = crypto.randomBytes(4).toString('hex')) {
  return roles.map(({role, name, farmName}) => ({
    role,
    name,
    farmName: farmName || '',
    email: `freshfarm-test-${runId}-${role}@example.com`,
    password: `${crypto.randomBytes(18).toString('base64url')}Aa1!`,
  }));
}

async function main() {
  const keyPath = process.env.GOOGLE_APPLICATION_CREDENTIALS;
  if (!keyPath) {
    throw new Error('Đặt GOOGLE_APPLICATION_CREDENTIALS tới file JSON service account của Firebase.');
  }
  const key = JSON.parse(fs.readFileSync(path.resolve(keyPath), 'utf8'));
  if (key.project_id !== projectId) {
    throw new Error(`Service account phải thuộc dự án ${projectId}.`);
  }
  initializeApp({credential: cert(key), projectId});
  const auth = getAuth();
  const db = getFirestore();
  const accounts = buildAccounts();
  const created = [];
  try {
    for (const account of accounts) {
      const user = await auth.createUser({
        email: account.email,
        password: account.password,
        displayName: account.name,
        emailVerified: true,
      });
      created.push(user.uid);
      await db.collection('users').doc(user.uid).set({
        id: user.uid,
        name: account.name,
        email: account.email,
        emailLower: account.email.toLowerCase(),
        phone: '',
        role: account.role,
        staffApproved: account.role === 'admin' || account.role === 'supplier',
        farmName: account.farmName,
        emailVerified: true,
        createdAtMs: Date.now(),
        verifiedAtMs: Date.now(),
        testAccount: true,
      });
    }
  } catch (error) {
    await Promise.allSettled(created.map(async (uid) => {
      await db.collection('users').doc(uid).delete();
      await auth.deleteUser(uid);
    }));
    throw error;
  }
  console.log('Đã tạo 4 tài khoản thử nghiệm trong Firebase:');
  console.table(accounts.map(({role, email, password}) => ({role, email, password})));
  console.log('Lưu thông tin đăng nhập ở nơi riêng tư. Các email @example.com chỉ dùng để thử vai trò, không nhận OTP.');
}

if (require.main === module) {
  main().catch((error) => {
    console.error('Không tạo được tài khoản thử nghiệm:', error.message);
    process.exitCode = 1;
  });
}

module.exports = {buildAccounts};
