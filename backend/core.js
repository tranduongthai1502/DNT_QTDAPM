'use strict';

const crypto = require('node:crypto');
const {initializeApp, cert} = require('firebase-admin/app');
const {getAuth} = require('firebase-admin/auth');
const {getFirestore} = require('firebase-admin/firestore');

initializeApp(process.env.FIREBASE_SERVICE_ACCOUNT_JSON ? {
  credential: cert(JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT_JSON)),
} : {});
const db = getFirestore();
const auth = getAuth();
const ttlMs = 5 * 60 * 1000;
const cooldownMs = 60 * 1000;
const maxAttempts = 5;
// Supplier applicants verify their email first, then wait for an admin to
// approve staff access. Admin accounts are never self-registered.
const validRoles = new Set(['customer', 'farmer', 'supplier']);
const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

function fail(status, message) {
  const error = new Error(message);
  error.status = status;
  throw error;
}

function handler(work) {
  return async (req, res) => {
      res.setHeader('Access-Control-Allow-Origin', '*');
      res.setHeader('Access-Control-Allow-Headers', 'Authorization, Content-Type');
      res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
      if (req.method === 'OPTIONS') {
        res.status(204).end();
        return;
      }
      if (req.method !== 'POST') {
        res.status(405).json({message: 'Phương thức không hợp lệ.'});
        return;
      }
      try {
        res.json(await work(req));
      } catch (error) {
        const status = error.status || 500;
        if (status === 500) console.error(error);
        res.status(status).json({message: status === 500 ?
          'Dịch vụ đang gặp lỗi. Vui lòng thử lại sau.' : error.message});
      }
    };
}

async function authenticatedUser(req) {
  const token = /^Bearer (.+)$/.exec(req.headers.authorization || '')?.[1];
  if (!token) fail(401, 'Vui lòng đăng nhập lại.');
  try {
    const decoded = await auth.verifyIdToken(token, true);
    return await auth.getUser(decoded.uid);
  } catch (_) {
    fail(401, 'Phiên đăng nhập đã hết hạn.');
  }
}

function emailOf(value) {
  const email = String(value || '').trim().toLowerCase();
  if (email.length > 254 || !emailPattern.test(email)) {
    fail(400, 'Địa chỉ email không hợp lệ.');
  }
  return email;
}

function otpHash(uid, purpose, code) {
  if (!process.env.OTP_HMAC_KEY || process.env.OTP_HMAC_KEY.length < 32) {
    fail(500, 'OTP_HMAC_KEY is missing');
  }
  return crypto.createHmac('sha256', process.env.OTP_HMAC_KEY)
    .update(`${uid}:${purpose}:${code}`).digest('hex');
}

function docFor(uid, purpose) {
  return db.collection('otp_codes').doc(`${purpose}_${uid}`);
}

function expiryResponse(message, expiresAtMs) {
  return {message, expiresAt: new Date(expiresAtMs).toISOString()};
}

async function sendEmail(to, code, purpose) {
  const {EMAILJS_SERVICE_ID, EMAILJS_TEMPLATE_ID,
    EMAILJS_PUBLIC_KEY, EMAILJS_PRIVATE_KEY} = process.env;
  if (![EMAILJS_SERVICE_ID, EMAILJS_TEMPLATE_ID,
    EMAILJS_PUBLIC_KEY, EMAILJS_PRIVATE_KEY].every(Boolean)) {
    fail(500, 'EmailJS is not configured');
  }
  const response = await fetch('https://api.emailjs.com/api/v1.0/email/send', {
    method: 'POST',
    headers: {'Content-Type': 'application/json'},
    body: JSON.stringify({
      service_id: EMAILJS_SERVICE_ID,
      template_id: EMAILJS_TEMPLATE_ID,
      user_id: EMAILJS_PUBLIC_KEY,
      accessToken: EMAILJS_PRIVATE_KEY,
      template_params: {
        to_email: to,
        otp_code: code,
        purpose: purpose === 'register' ? 'Xác minh đăng ký' : 'Đặt lại mật khẩu',
        expires_minutes: '5',
      },
    }),
    signal: AbortSignal.timeout(12000),
  });
  if (!response.ok) {
    console.error('EmailJS rejected email', response.status, await response.text());
    fail(503, 'Không gửi được email. Vui lòng thử lại sau.');
  }
}

async function issueOtp(uid, email, purpose) {
  const ref = docFor(uid, purpose);
  const now = Date.now();
  const code = String(crypto.randomInt(100000, 1000000));
  const requestId = crypto.randomUUID();
  const expiresAtMs = now + ttlMs;
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const old = snap.data();
    if (old && now - old.createdAtMs < cooldownMs) {
      fail(429, 'Vui lòng đợi 60 giây trước khi yêu cầu mã mới.');
    }
    tx.set(ref, {
      uid, purpose, hash: otpHash(uid, purpose, code), requestId,
      createdAtMs: now, expiresAtMs, attempts: 0, status: 'pending',
    });
  });
  try {
    await sendEmail(email, code, purpose);
    await db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      if (snap.data()?.requestId !== requestId) fail(409, 'Mã đã được thay thế.');
      tx.update(ref, {status: 'active'});
    });
  } catch (error) {
    await db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      if (snap.data()?.requestId === requestId && snap.data()?.status === 'pending') {
        tx.delete(ref);
      }
    });
    throw error;
  }
  return expiresAtMs;
}

async function consumeOtp(uid, purpose, inputCode, onSuccess) {
  const code = String(inputCode || '').trim();
  if (!/^\d{6}$/.test(code)) fail(400, 'Vui lòng nhập mã OTP 6 chữ số.');
  const ref = docFor(uid, purpose);
  const matched = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const record = snap.data();
    if (!record || record.status !== 'active') {
      fail(400, 'Không tìm thấy mã OTP đang có hiệu lực.');
    }
    if (Date.now() > record.expiresAtMs) fail(400, 'Mã OTP đã hết hạn.');
    if (record.attempts >= maxAttempts) fail(429, 'Bạn đã nhập sai quá 5 lần.');
    const given = Buffer.from(otpHash(uid, purpose, code), 'hex');
    const expected = Buffer.from(record.hash, 'hex');
    if (given.length !== expected.length || !crypto.timingSafeEqual(given, expected)) {
      tx.update(ref, {attempts: record.attempts + 1});
      return false;
    }
    tx.update(ref, {status: 'consumed', consumedAtMs: Date.now()});
    if (onSuccess) onSuccess(tx);
    return true;
  });
  if (!matched) fail(400, 'Mã OTP không chính xác.');
}

exports.sendRegistrationOtp = handler(async (req) => {
  const user = await authenticatedUser(req);
  if (!user.email) fail(400, 'Tài khoản chưa có email.');
  const ref = db.collection('users').doc(user.uid);
  const current = (await ref.get()).data();
  if (current?.emailVerified === true) fail(409, 'Tài khoản đã được xác minh.');
  let role = current?.role;
  let name = current?.name;
  let farmName = current?.farmName;
  if (!current) {
    role = String(req.body?.role || '');
    name = String(req.body?.name || '').trim();
    farmName = String(req.body?.farmName || '').trim();
    if (!validRoles.has(role) || name.length < 1 || name.length > 100 || farmName.length > 100) {
      fail(400, 'Thông tin đăng ký không hợp lệ.');
    }
    await ref.create({
      id: user.uid, email: user.email, emailLower: user.email.toLowerCase(),
      name, role, farmName: role === 'farmer' ? farmName : '',
      phone: '', emailVerified: false, staffApproved: false,
      createdAtMs: Date.now(),
    });
  } else if (!validRoles.has(role)) {
    fail(403, 'Vai trò tài khoản không hợp lệ.');
  }
  const expires = await issueOtp(user.uid, user.email, 'register');
  return expiryResponse('Mã OTP đã được gửi đến email của bạn.', expires);
});

exports.verifyRegistrationOtp = handler(async (req) => {
  const user = await authenticatedUser(req);
  const ref = db.collection('users').doc(user.uid);
  if (!(await ref.get()).exists) fail(404, 'Không tìm thấy hồ sơ tài khoản.');
  await consumeOtp(user.uid, 'register', req.body?.code, (tx) => {
    tx.update(ref, {emailVerified: true, verifiedAtMs: Date.now()});
  });
  try {
    await auth.updateUser(user.uid, {emailVerified: true});
  } catch (error) {
    // The Firestore profile is authoritative for app access. Do not ask the
    // user to reuse an already consumed code if the Auth flag sync fails.
    console.error('Could not sync Firebase Auth emailVerified flag', error);
  }
  return {message: 'Xác minh email thành công.'};
});

exports.sendResetOtp = handler(async (req) => {
  const email = emailOf(req.body?.email);
  let user;
  try {
    user = await auth.getUserByEmail(email);
  } catch (error) {
    if (error.code === 'auth/user-not-found') {
      return expiryResponse('Nếu email đã đăng ký, mã OTP sẽ được gửi đến hộp thư.', Date.now() + ttlMs);
    }
    throw error;
  }
  const expires = await issueOtp(user.uid, email, 'reset');
  return expiryResponse('Nếu email đã đăng ký, mã OTP sẽ được gửi đến hộp thư.', expires);
});

exports.resetPasswordWithOtp = handler(async (req) => {
  const email = emailOf(req.body?.email);
  const password = String(req.body?.newPassword || '');
  if (password.length < 8 || password.length > 128) {
    fail(400, 'Mật khẩu mới phải có từ 8 đến 128 ký tự.');
  }
  let user;
  try {
    user = await auth.getUserByEmail(email);
  } catch (error) {
    if (error.code === 'auth/user-not-found') fail(400, 'Mã OTP không hợp lệ.');
    throw error;
  }
  await consumeOtp(user.uid, 'reset', req.body?.code);
  try {
    await auth.updateUser(user.uid, {password});
  } catch (error) {
    console.error('Password update failed', error);
    await docFor(user.uid, 'reset').update({status: 'active'});
    fail(503, 'Không thể đặt lại mật khẩu. Vui lòng thử lại.');
  }
  try {
    await auth.revokeRefreshTokens(user.uid);
  } catch (error) {
    console.error('Could not revoke existing sessions', error);
  }
  return {message: 'Đặt lại mật khẩu thành công.'};
});

async function profileFor(req, allowedRoles) {
  const user = await authenticatedUser(req);
  const profile = (await db.collection('users').doc(user.uid).get()).data();
  if (!profile || profile.emailVerified !== true || !allowedRoles.includes(profile.role) ||
      profile.accessDisabled === true ||
      (['admin', 'supplier'].includes(profile.role) && profile.staffApproved !== true)) {
    fail(403, 'Tài khoản không có quyền thực hiện thao tác này.');
  }
  return {uid: user.uid, role: profile.role};
}

function requiredText(value, label, maxLength) {
  const result = String(value || '').trim();
  if (!result || result.length > maxLength) fail(400, `${label} không hợp lệ.`);
  return result;
}

const nextOrderStatus = Object.freeze({
  pending: 'confirmed',
  confirmed: 'packing',
  packing: 'shipping',
  shipping: 'delivered',
});

exports.createOrder = handler(async (req) => {
  const {uid} = await profileFor(req, ['customer']);
  const body = req.body || {};
  const userName = requiredText(body.userName, 'Họ tên', 100);
  const userPhone = requiredText(body.userPhone, 'Số điện thoại', 20);
  const shippingAddress = requiredText(body.shippingAddress, 'Địa chỉ', 300);
  const note = String(body.note || '').trim();
  if (note.length > 500) fail(400, 'Ghi chú đơn hàng quá dài.');
  const paymentMethod = body.paymentMethod;
  if (!['cod', 'vietqr'].includes(paymentMethod)) fail(400, 'Phương thức thanh toán không hợp lệ.');
  const deliveryPartner = requiredText(body.deliveryPartner, 'Đơn vị vận chuyển', 100);
  const requestId = requiredText(body.requestId, 'Mã yêu cầu', 80);
  if (!/^[a-zA-Z0-9-]{8,80}$/.test(requestId)) fail(400, 'Mã yêu cầu không hợp lệ.');
  if (!Array.isArray(body.items) || body.items.length < 1 || body.items.length > 50) {
    fail(400, 'Giỏ hàng không hợp lệ.');
  }
  const quantities = new Map();
  for (const item of body.items) {
    const productId = requiredText(item?.productId, 'Mã sản phẩm', 100);
    const quantity = item?.quantity;
    if (!Number.isSafeInteger(quantity) || quantity < 1 || quantity > 999) {
      fail(400, 'Số lượng sản phẩm không hợp lệ.');
    }
    if (quantities.has(productId)) fail(400, 'Giỏ hàng có sản phẩm trùng lặp.');
    quantities.set(productId, quantity);
  }

  const requestRef = db.collection('order_requests').doc(`${uid}_${requestId}`);
  const productRefs = [...quantities.keys()].map((id) => db.collection('products').doc(id));
  const result = await db.runTransaction(async (tx) => {
    const existing = await tx.get(requestRef);
    if (existing.exists) {
      const saved = await tx.get(db.collection('orders').doc(existing.data().orderId));
      if (!saved.exists) fail(409, 'Không tìm thấy đơn hàng đã tạo.');
      return saved.data();
    }
    const snapshots = await Promise.all(productRefs.map((ref) => tx.get(ref)));
    const items = [];
    let totalAmount = 0;
    for (let i = 0; i < snapshots.length; i++) {
      const product = snapshots[i].data();
      const quantity = quantities.get(productRefs[i].id);
      if (!product || !Number.isSafeInteger(product.stockQuantity) || product.stockQuantity < quantity) {
        fail(409, `Sản phẩm ${productRefs[i].id} không đủ tồn kho.`);
      }
      if (!Number.isFinite(product.price) || product.price < 0) fail(409, 'Giá sản phẩm không hợp lệ.');
      items.push({
        productId: productRefs[i].id, productName: product.name || '',
        imageUrl: product.imageUrl || '', price: product.price,
        quantity, unit: product.unit || 'kg',
      });
      totalAmount += product.price * quantity;
    }
    const shippingFee = totalAmount >= 300000 ? 0 : 25000;
    const discountAmount = totalAmount >= 400000 ? 30000 : 0;
    const now = Date.now();
    const orderId = `FF-${new Date(now).toISOString().slice(0, 10).replaceAll('-', '')}-${crypto.randomBytes(4).toString('hex').toUpperCase()}`;
    const order = {
      id: orderId, userId: uid, userName, userPhone, shippingAddress, note,
      items, totalAmount, shippingFee, discountAmount,
      finalAmount: Math.max(0, totalAmount + shippingFee - discountAmount),
      paymentMethod, isPaid: false, paymentStatus: paymentMethod === 'vietqr' ? 'pending' : 'cod',
      status: 'pending', createdAt: new Date(now).toISOString(), createdAtMs: now,
      deliveryTrackingCode: '',
      deliveryPartner,
    };
    for (let i = 0; i < productRefs.length; i++) {
      tx.update(productRefs[i], {stockQuantity: snapshots[i].data().stockQuantity - quantities.get(productRefs[i].id)});
    }
    tx.create(db.collection('orders').doc(orderId), order);
    tx.set(requestRef, {uid, orderId, createdAtMs: now});
    return order;
  });
  return {order: result};
});

exports.advanceOrder = handler(async (req) => {
  await profileFor(req, ['supplier', 'admin']);
  const orderId = requiredText(req.body?.orderId, 'Mã đơn', 100);
  const ref = db.collection('orders').doc(orderId);
  const order = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) fail(404, 'Không tìm thấy đơn hàng.');
    const current = snap.data();
    const status = nextOrderStatus[current.status];
    if (!status) fail(409, 'Đơn hàng không thể chuyển trạng thái.');
    const updated = {...current, status};
    if (status === 'delivered' && current.paymentMethod === 'cod') {
      updated.isPaid = true;
      updated.paymentStatus = 'collected';
    }
    tx.update(ref, updated);
    return updated;
  });
  return {order};
});

exports.cancelOrder = handler(async (req) => {
  const {uid, role} = await profileFor(req, ['customer', 'supplier', 'admin']);
  const orderId = requiredText(req.body?.orderId, 'Mã đơn', 100);
  const ref = db.collection('orders').doc(orderId);
  const order = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) fail(404, 'Không tìm thấy đơn hàng.');
    const current = snap.data();
    if (role === 'customer' && current.userId !== uid) fail(403, 'Không có quyền hủy đơn này.');
    if (!['pending', 'confirmed'].includes(current.status) || current.isPaid) {
      fail(409, 'Đơn hàng không thể hủy ở trạng thái hiện tại.');
    }
    const refs = current.items.map((item) => db.collection('products').doc(item.productId));
    const products = await Promise.all(refs.map((productRef) => tx.get(productRef)));
    products.forEach((product, i) => {
      if (product.exists) {
        tx.update(refs[i], {stockQuantity: (product.data().stockQuantity || 0) + current.items[i].quantity});
      }
    });
    const updated = {...current, status: 'cancelled'};
    tx.update(ref, updated);
    return updated;
  });
  return {order};
});

exports.confirmPayment = handler(async (req) => {
  await profileFor(req, ['admin']);
  const orderId = requiredText(req.body?.orderId, 'Mã đơn', 100);
  const bankReference = requiredText(req.body?.bankReference, 'Mã giao dịch ngân hàng', 100);
  const ref = db.collection('orders').doc(orderId);
  const paymentRef = db.collection('payment_refs').doc(crypto.createHash('sha256').update(bankReference).digest('hex'));
  const order = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const usedReference = await tx.get(paymentRef);
    if (!snap.exists) fail(404, 'Không tìm thấy đơn hàng.');
    if (usedReference.exists) fail(409, 'Mã giao dịch đã dùng cho đơn hàng khác.');
    const current = snap.data();
    if (current.paymentMethod !== 'vietqr' || current.status === 'cancelled' || current.isPaid) {
      fail(409, 'Đơn hàng không thể xác nhận thanh toán.');
    }
    const updated = {...current, isPaid: true, paymentStatus: 'verified', bankReference,
      paymentVerifiedAtMs: Date.now()};
    tx.update(ref, updated);
    tx.create(paymentRef, {orderId, bankReference, verifiedAtMs: updated.paymentVerifiedAtMs});
    return updated;
  });
  return {order};
});

exports.manageUser = handler(async (req) => {
  const {uid: actorUid} = await profileFor(req, ['admin']);
  const targetUid = requiredText(req.body?.targetUid, 'Mã người dùng', 128);
  if (targetUid === actorUid) fail(400, 'Không thể thay đổi quyền của chính mình.');
  const action = req.body?.action;
  const role = req.body?.role;
  if (!['setRole', 'setDisabled'].includes(action)) fail(400, 'Thao tác không hợp lệ.');
  if (action === 'setRole' && !['customer', 'farmer', 'supplier', 'admin'].includes(role)) {
    fail(400, 'Vai trò không hợp lệ.');
  }
  if (action === 'setDisabled' && typeof req.body?.disabled !== 'boolean') {
    fail(400, 'Trạng thái tài khoản không hợp lệ.');
  }
  const ref = db.collection('users').doc(targetUid);
  const profile = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) fail(404, 'Không tìm thấy tài khoản.');
    const current = snap.data();
    if (current.emailVerified !== true) fail(409, 'Tài khoản chưa xác minh email.');
    const changes = action === 'setRole'
      ? {role, staffApproved: role === 'supplier' || role === 'admin'}
      : {accessDisabled: req.body.disabled};
    tx.update(ref, {...changes, accessUpdatedBy: actorUid, accessUpdatedAtMs: Date.now()});
    return {...current, ...changes};
  });
  return {user: {id: targetUid, role: profile.role,
    staffApproved: profile.staffApproved === true,
    accessDisabled: profile.accessDisabled === true}};
});
