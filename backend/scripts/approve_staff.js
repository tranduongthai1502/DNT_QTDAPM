'use strict';

const fs = require('node:fs');
const path = require('node:path');
const {initializeApp, cert} = require('firebase-admin/app');
const {getFirestore} = require('firebase-admin/firestore');

async function main() {
  const uid = process.argv[2];
  const keyPath = process.env.GOOGLE_APPLICATION_CREDENTIALS;
  if (!uid || !/^[a-zA-Z0-9_-]{6,128}$/.test(uid) || !keyPath) {
    throw new Error('Dùng: GOOGLE_APPLICATION_CREDENTIALS=service-account.json node scripts/approve_staff.js FIREBASE_UID');
  }
  const key = JSON.parse(fs.readFileSync(path.resolve(keyPath), 'utf8'));
  if (key.project_id !== 'dnt-q-90cae') {
    throw new Error('Service account không thuộc dự án FreshFarm.');
  }
  initializeApp({credential: cert(key), projectId: key.project_id});
  const ref = getFirestore().collection('users').doc(uid);
  const snap = await ref.get();
  const profile = snap.data();
  if (!profile || !['admin', 'supplier'].includes(profile.role) || profile.emailVerified !== true) {
    throw new Error('UID phải là tài khoản admin hoặc supplier đã xác minh trong Firestore.');
  }
  await ref.update({staffApproved: true, staffApprovedAtMs: Date.now()});
  console.log(`Đã phê duyệt ${profile.role}: ${uid}`);
}

if (require.main === module) {
  main().catch((error) => {
    console.error(error.message);
    process.exitCode = 1;
  });
}
