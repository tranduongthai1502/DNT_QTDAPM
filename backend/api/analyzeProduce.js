'use strict';

const {initializeApp, getApps, cert} = require('firebase-admin/app');
const {getAuth} = require('firebase-admin/auth');
const {getFirestore} = require('firebase-admin/firestore');
const {classifyGeminiError} = require('../gemini_error');

const allowedTypes = new Set(['image/jpeg', 'image/png', 'image/webp']);
const maxBytes = 2 * 1024 * 1024;

function safeText(value, limit = 180) {
  return typeof value === 'string' ? value.trim().slice(0, limit) : '';
}

module.exports = async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Headers', 'Authorization, Content-Type');
  res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
  if (req.method === 'OPTIONS') return res.status(204).end();
  if (req.method !== 'POST') return res.status(405).json({message: 'Phương thức không hợp lệ.'});
  const key = process.env.GEMINI_API_KEY;
  if (!key) return res.status(503).json({message: 'Chưa cấu hình dịch vụ nhận diện ảnh.'});
  const token = /^Bearer (.+)$/.exec(req.headers.authorization || '')?.[1];
  if (!token) return res.status(401).json({message: 'Vui lòng đăng nhập.'});
  const mimeType = req.body?.mimeType;
  const imageBase64 = req.body?.imageBase64;
  if (!allowedTypes.has(mimeType) || typeof imageBase64 !== 'string' ||
      imageBase64.length < 100 || imageBase64.length > Math.ceil(maxBytes * 4 / 3) + 8 ||
      !/^[A-Za-z0-9+/]+={0,2}$/.test(imageBase64)) {
    return res.status(400).json({message: 'Ảnh phải là JPEG, PNG hoặc WebP và nhỏ hơn 2 MB.'});
  }
  const bytes = Buffer.from(imageBase64, 'base64');
  if (bytes.length > maxBytes || bytes.length === 0) {
    return res.status(400).json({message: 'Ảnh phải nhỏ hơn 2 MB.'});
  }
  try {
    if (!getApps().length) initializeApp({credential: cert(JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT_JSON))});
    const user = await getAuth().verifyIdToken(token, true);
    const db = getFirestore();
    const profile = (await db.collection('users').doc(user.uid).get()).data();
    if (profile?.role !== 'customer' || profile.emailVerified !== true || profile.accessDisabled === true) {
      return res.status(403).json({message: 'Tài khoản không có quyền nhận diện ảnh.'});
    }
    const today = new Date().toISOString().slice(0, 10);
    const usageRef = db.collection('ai_usage').doc(`${user.uid}_${today}`);
    const now = Date.now();
    await db.runTransaction(async (tx) => {
      const old = (await tx.get(usageRef)).data();
      if ((old?.count || 0) >= 10 || now - (old?.lastAtMs || 0) < 30000) {
        const error = new Error('Bạn đã đạt giới hạn nhận diện. Vui lòng thử lại sau.');
        error.status = 429;
        throw error;
      }
      tx.set(usageRef, {uid: user.uid, date: today, count: (old?.count || 0) + 1, lastAtMs: now});
    });
    const model = process.env.GEMINI_MODEL || 'gemini-3.5-flash-lite';
    if (!/^[a-zA-Z0-9._-]+$/.test(model)) throw new Error('Invalid Gemini model');
    const response = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`, {
        method: 'POST',
        headers: {'Content-Type': 'application/json', 'x-goog-api-key': key},
        body: JSON.stringify({
          contents: [{role: 'user', parts: [
            {text: 'Phân tích ảnh nông sản bằng tiếng Việt. Chỉ dựa trên chi tiết nhìn thấy. Trả JSON gồm produceType (tên loại nông sản hoặc "Không xác định"), condition ("Tươi", "Chín", "Có dấu hiệu hư hỏng", hoặc "Không đủ thông tin"), visibleSigns (mảng tối đa 3 dấu hiệu quan sát được), confidence ("Thấp", "Trung bình", "Cao"). Nếu ảnh không rõ hoặc không phải nông sản, dùng Không xác định/Không đủ thông tin. Không suy đoán độ an toàn thực phẩm, hóa chất, vi khuẩn hay chất lượng bên trong.'},
            {inline_data: {mime_type: mimeType, data: imageBase64}},
          ]}],
          generationConfig: {responseMimeType: 'application/json', temperature: 0.2, maxOutputTokens: 500},
        }),
        signal: AbortSignal.timeout(20000),
      },
    );
    if (!response.ok) {
      const providerError = await response.json().catch(() => null);
      const failure = classifyGeminiError(response.status, providerError);
      console.error('Gemini image analysis failed', failure.diagnostic);
      return res.status(failure.status).json({message: failure.message, ...failure.diagnostic});
    }
    const payload = await response.json();
    const raw = payload.candidates?.[0]?.content?.parts?.map((part) => part.text || '').join('') || '';
    const result = JSON.parse(raw);
    return res.status(200).json({
      produceType: safeText(result.produceType, 100) || 'Không xác định',
      condition: safeText(result.condition, 80) || 'Không đủ thông tin',
      visibleSigns: Array.isArray(result.visibleSigns)
        ? result.visibleSigns.slice(0, 3).map((sign) => safeText(sign)).filter(Boolean) : [],
      confidence: safeText(result.confidence, 30) || 'Thấp',
      note: 'Đánh giá từ ảnh chỉ để tham khảo; không thay thế kiểm định chất lượng và an toàn thực phẩm.',
    });
  } catch (error) {
    if (error.status === 429) return res.status(429).json({message: error.message});
    if (error.code?.startsWith('auth/')) return res.status(401).json({message: 'Phiên đăng nhập đã hết hạn.'});
    console.error('Produce image analysis failed', error);
    return res.status(503).json({message: 'Không thể phân tích ảnh lúc này. Vui lòng thử lại.'});
  }
};
