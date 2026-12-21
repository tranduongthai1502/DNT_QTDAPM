'use strict';

const {initializeApp, getApps, cert} = require('firebase-admin/app');
const {getFirestore} = require('firebase-admin/firestore');

function escapeHtml(value) {
  return String(value ?? '').replace(/[&<>"']/g, (char) => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
  })[char]);
}

function page(title, content) {
  return `<!doctype html><html lang="vi"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="color-scheme" content="light"><title>${escapeHtml(title)} · FreshFarm</title>
<style>*{box-sizing:border-box}body{margin:0;background:#f4f5ef;color:#203326;font:16px/1.55 system-ui,-apple-system,sans-serif}
header{background:#236b2d;color:white;padding:24px 18px}header div,main{max-width:760px;margin:auto}header strong{font-size:23px}
main{padding:20px 14px 44px}.card{background:white;border:1px solid #dae4d8;border-radius:18px;padding:20px;margin:14px 0;box-shadow:0 4px 18px #193c1710}
h1{font-size:28px;line-height:1.25;margin:4px 0 10px}h2{font-size:19px;margin:0 0 12px}p{margin:8px 0}.muted{color:#647267}.tag{display:inline-block;background:#e7f4e9;color:#176322;border-radius:99px;padding:5px 11px;font-weight:700;font-size:13px}
dl{display:grid;grid-template-columns:minmax(130px,35%) 1fr;gap:9px 12px;margin:0}dt{color:#637267}dd{margin:0;font-weight:600;overflow-wrap:anywhere}
img{width:100%;max-height:330px;object-fit:cover;border-radius:14px;margin-top:12px}ol{padding-left:22px}li{padding:7px 0}small{color:#647267}code{overflow-wrap:anywhere}</style></head>
<body><header><div><strong>🌱 FreshFarm</strong><br>Truy xuất nguồn gốc nông sản</div></header><main>${content}</main></body></html>`;
}

module.exports = async (req, res) => {
  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  res.setHeader('Cache-Control', 'no-store');
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('Content-Security-Policy', "default-src 'none'; img-src https: data:; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'");
  if (req.method !== 'GET' && req.method !== 'HEAD') {
    res.status(405).send(page('Phương thức không hợp lệ', '<div class="card">Phương thức không hợp lệ.</div>'));
    return;
  }
  const code = String(req.query?.code ?? '').trim().toUpperCase();
  if (!/^BATCH-[A-Z0-9-]{1,100}$/.test(code)) {
    res.status(400).send(page('Mã lô không hợp lệ', '<div class="card">Mã QR không hợp lệ.</div>'));
    return;
  }
  try {
    if (!getApps().length) {
      initializeApp(process.env.FIRESTORE_EMULATOR_HOST
        ? {projectId: process.env.GCLOUD_PROJECT || 'demo-freshfarm'}
        : {credential: cert(JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT_JSON))});
    }
    const snapshot = await getFirestore().collection('batches').doc(code).get();
    if (!snapshot.exists) {
      res.status(404).send(page('Không tìm thấy lô hàng', '<div class="card">Không tìm thấy dữ liệu cho mã lô này.</div>'));
      return;
    }
    const batch = snapshot.data();
    const fields = [
      ['Mã lô', code], ['Nông trại', batch.farmName], ['Vùng trồng', batch.farmLocation],
      ['Ngày thu hoạch', batch.harvestDate], ['Hạn sử dụng', batch.expiryDate],
      ['Tiêu chuẩn khai báo', batch.certType], ['Số giấy chứng nhận', batch.certNumber],
      ['Đơn vị cấp', batch.certAuthority], ['Cán bộ kiểm định', batch.inspectorName],
      ['Kết quả xét nghiệm', batch.testResults], ['Sản lượng', `${batch.totalYieldKg ?? 0} kg`],
    ];
    const details = fields.map(([label, value]) => `<dt>${escapeHtml(label)}</dt><dd>${escapeHtml(value || 'Chưa cập nhật')}</dd>`).join('');
    const timeline = (Array.isArray(batch.timeline) ? batch.timeline : [])
      .map((step) => `<li><strong>${escapeHtml(step.title)}</strong><br><small>${escapeHtml(step.timestamp)} · ${escapeHtml(step.location)}</small><br>${escapeHtml(step.description)}</li>`).join('');
    const imageUrl = String(batch.imageUrl || '');
    const image = /^(https:\/\/|data:image\/jpeg;base64,)/i.test(imageUrl)
      ? `<img src="${escapeHtml(imageUrl)}" alt="Ảnh lô nông sản">` : '';
    const content = `<section class="card"><span class="tag">${escapeHtml(batch.certType || 'Nông sản')}</span>
      <h1>${escapeHtml(batch.productName || 'Lô nông sản')}</h1><p class="muted">Mã: <code>${escapeHtml(code)}</code></p>${image}</section>
      <section class="card"><h2>Thông tin lô hàng</h2><dl>${details}</dl></section>
      <section class="card"><h2>Hành trình lô hàng</h2>${timeline ? `<ol>${timeline}</ol>` : '<p>Chưa cập nhật hành trình.</p>'}</section>
      <p class="muted"><small>Dữ liệu do đơn vị tạo lô khai báo. Tem QR giúp tra cứu hồ sơ; chứng nhận cần được đối chiếu với đơn vị cấp.</small></p>`;
    res.status(200).send(page(batch.productName || 'Lô nông sản', content));
  } catch (error) {
    console.error('Public batch lookup failed', error);
    res.status(500).send(page('Không thể tải lô hàng', '<div class="card">Không thể tải thông tin lô hàng. Vui lòng thử lại sau.</div>'));
  }
};

module.exports.escapeHtml = escapeHtml;
