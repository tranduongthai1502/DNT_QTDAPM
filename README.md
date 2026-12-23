# FRESHFARM – HỆ THỐNG THƯƠNG MẠI ĐIỆN TỬ NÔNG SẢN SẠCH & TRUY XUẤT NGUỒN GỐC QR ĐỘNG

> **ĐỒ ÁN CUỐI KỲ TÍCH HỢP CHO 02 MÔN HỌC:**  
> 1. **QUẢN TRỊ DỰ ÁN PHẦN MỀM (QTDAPM)**  
> 2. **PHÁT TRIỂN ỨNG DỤNG ĐA NỀN TẢNG (DNT)**  
>
> **Đơn vị đào tạo:** Trường Đại học Công nghệ Thông tin & Truyền thông Việt - Hàn (VKU) – Đại học Đà Nẵng  
> **Khoa:** Khoa học Máy tính | **Lớp sinh hoạt:** 23SE3  
> **Giảng viên hướng dẫn:** ThS. Võ Văn Lường  
>
> **Nhóm sinh viên thực hiện:**
> - **Trần Dương Thái** – 23IT249 (Trưởng nhóm / PM, Mobile Lead)
> - **Bùi Nguyễn Toàn** – 23IT277 (Backend Lead, Database Architect)
> - **Nguyễn Thành Thịnh** – 23IT262 (Backend & Database Developer)
> - **Lê Thị Diệu Tâm** – 23IT244 (Frontend Lead, Tester & BA)

----

## I. TỔNG QUAN DỰ ÁN VÀ TÍNH ĐỒNG BỘ 2 MÔN HỌC

Hệ thống **FRESHFARM** được xây dựng với mục tiêu giải quyết bài toán nhức nhối trong ngành nông nghiệp Việt Nam: **thực phẩm bẩn, thiếu minh bạch nguồn gốc và tình trạng thương lái ép giá nông dân**. 

Dự án được thiết kế đồng bộ 100% giữa hai góc nhìn:

```
┌────────────────────────────────────────────────────────┐
│               HỆ THỐNG FRESHFARM VKU                   │
├───────────────────────────┬────────────────────────────┤
│   QUẢN TRỊ DỰ ÁN (SPM)   │   ĐA NỀN TẢNG (FLUTTER)    │
├───────────────────────────┼────────────────────────────┤
│ • 40 gói công việc WBS    │ • 10 Module hoàn chỉnh     │
│ • Dự toán Delphi/PERT     │ • 4 Vai trò (RBAC)         │
│ • Điều hành EVM (CPI, SPI)│ • Quét QR dưới 1.5s        │
│ • Project Plan 365 / XML  │ • Sinh VietQR Napas 247    │
│ • Quản lý rủi ro & chất   │ • Backend Firebase BaaS    │
│   lượng 3 lớp nghiêm ngặt │ • Chạy đa nền tảng mượt mà │
└───────────────────────────┴────────────────────────────┘
```

---

## II. 10 PHÂN HỆ NGHIỆP VỤ CỐT LÕI

Ứng dụng hiện thực hóa trọn vẹn 10 phân hệ đã cam kết trong WBS và Báo cáo Chương 4:

1. **Xác thực & Phân quyền đa vai trò (RBAC):** Hỗ trợ 4 tác nhân hệ thống:
   - **Người tiêu dùng (Customer):** Mua hàng, lọc tiêu chuẩn VietGAP, quét QR, thanh toán VietQR.
   - **Nhà sản xuất / Nông hộ (Farmer):** Quản lý nông trại, tạo lô hàng, sinh tem QR truy xuất.
   - **Nhà cung cấp / Kho hàng (Supplier):** Quản lý tồn kho FIFO, cảnh báo hết hàng, điều phối xuất kho.
   - **Quản trị viên (Admin):** Dashboard doanh thu, biểu đồ phân tích đơn hàng, Dashboard EVM dự án.
2. **Danh mục & Hồ sơ nông sản sạch:** Quản lý sản phẩm với hình ảnh chất lượng cao, chứng nhận VietGAP, GlobalGAP, Organic USDA, OCOP 4 sao, vùng trồng và số lượng tồn kho.
3. **Giỏ hàng & Quản lý phiên mua sắm:** Đồng bộ dữ liệu, tự động tính phí vận chuyển, miễn phí ship cho đơn >300.000đ, chiết khấu đơn lớn >400.000đ.
4. **Máy trạng thái đơn hàng (State Machine Pattern):** Quản lý vòng đời đơn qua 5 trạng thái: `Chờ xác nhận → Đã duyệt → Đang đóng gói → Đang giao → Đã giao / Hủy`.
5. **Thanh toán VietQR Napas 247 & COD:** Tạo mã chuyển khoản cho tài khoản ngân hàng đã cấu hình, đúng số tiền và nội dung `FF <mã_đơn>`. Quản trị viên đối soát và xác nhận thanh toán thủ công.
6. **Quản lý Hộ sản xuất & Nguồn cung:** Quản lý hồ sơ trang trại, diện tích canh tác (ha), giấy chứng nhận VietGAP, sản lượng cam kết và nhật ký mùa vụ.
7. **Quản lý Kho & Lô hàng (Batch/Lot):** Quản lý tồn kho theo lô, cảnh báo tự động khi chạm ngưỡng tồn kho tối thiểu (<45 sản phẩm).
8. **Điều phối Vận chuyển chuyên dụng:** Quản lý mã vận đơn (Tracking Code), nhiệt độ xe lạnh bảo quản nông sản 18°C - 22°C (AhaMove, Giao Hàng Nhanh, Viettel Post).
9. **Truy xuất nguồn gốc QR Code động (<1.5 giây):** Quét mã QR bằng Camera di động hoặc chọn nhanh mã mẫu để xem **Interactive Timeline 5 bước** (Gieo giống → Chăm sóc hữu cơ → Kiểm định VietGAP tại đồng → Thu hoạch đóng gói → Xuất kho bảo quản).
10. **Bảng điều khiển Admin & EVM Dashboard:** Tích hợp trực tiếp các chỉ số quản trị dự án học thuật ($BAC, PV, EV, AC, CPI, SPI, CV, SV$) và tỉ lệ đóng góp 25% của 4 thành viên lên biểu đồ trực quan `fl_chart`.

---

## III. KIẾN TRÚC KỸ THUẬT & CÔNG NGHỆ

- **Framework:** Flutter 3.x (Dart 3.x)
- **Quản lý trạng thái (State Management):** `Provider` (Kiến trúc phân tầng sạch Clean Architecture / Feature-first)
- **Cơ sở dữ liệu & Backend:** Google Firebase
  - **Cloud Firestore:** Lưu trữ tài liệu NoSQL với cấu trúc Collections (`products`, `orders`, `batches`, `farms`, `users`).
  - **Firebase Authentication:** Định danh và phân quyền RBAC.
  - **Firebase Storage & Hosting:** Lưu trữ ảnh nông sản và triển khai bản build Web.
  - **Firestore Security Rules:** Bảo mật dữ liệu chống IDOR và NoSQL Injection.
  - **Firestore Composite Indexes:** Tối ưu hóa tốc độ truy vấn QR dưới 1.5 giây.
- **Thư viện chuyên dụng:**
  - `mobile_scanner`: Quét mã QR bằng Camera phần cứng.
  - `qr_flutter`: Sinh mã QR động cho lô hàng và VietQR Napas 247.
  - `fl_chart`: Vẽ biểu đồ cột và xu hướng đơn hàng.
  - `intl`: Định dạng tiền tệ Việt Nam Đồng (VND) và ngày giờ.
  - `shared_preferences`: Bộ nhớ đệm cục bộ (Offline-first Persistence).

---

## IV. HƯỚNG DẪN CÀI ĐẶT & CHẠY ỨNG DỤNG

### 1. Yêu cầu môi trường
- Đã cài đặt **Flutter SDK** (khuyến nghị Flutter 3.20 trở lên).
- Trình duyệt **Google Chrome** hoặc thiết bị di động / máy ảo Android/iOS.

### 2. Cài đặt các gói phụ thuộc
```bash
cd DNT_CK
flutter pub get
```

### 3. Chạy ứng dụng trên Trình duyệt Web (Chrome)
*(Khuyến nghị khi thuyết trình trên máy tính giảng đường)*:
```bash
flutter run -d chrome
```

### Cấu hình tài khoản nhận VietQR

VietQR dùng ba giá trị trong bản build Flutter web, không lấy từ biến môi trường của backend Vercel:

| Tên | Giá trị cần nhập |
| --- | --- |
| `VIETQR_BANK_ID` | Mã BIN 6 chữ số của ngân hàng nhận tiền. Tra tại https://www.vietqr.io/api-bank. |
| `VIETQR_ACCOUNT_NUMBER` | Số tài khoản nhận tiền tại ngân hàng đó. |
| `VIETQR_ACCOUNT_NAME` | Tên chủ tài khoản đúng theo ngân hàng, nên viết hoa không dấu. |

Sao chép `vietqr.local.json.example` thành `vietqr.local.json`, sau đó điền ba giá trị trên trong tệp mới. Tệp `vietqr.local.json` đã được Git bỏ qua. Không nhập dấu ngoặc kép vào bên trong giá trị số tài khoản.

```bash
cp vietqr.local.json.example vietqr.local.json
flutter run -d chrome --dart-define-from-file=vietqr.local.json
```

Để cập nhật trang Firebase Hosting sau khi đã kiểm tra đúng tài khoản nhận:

```bash
flutter build web --dart-define-from-file=vietqr.local.json
firebase deploy --only hosting --project dnt-q-90cae
```

Trước khi nhận đơn thật, dùng ứng dụng ngân hàng quét mã trên một đơn thử và đối chiếu **ngân hàng, tên người nhận, số tài khoản, số tiền, nội dung chuyển khoản**. QR chỉ tạo thông tin chuyển khoản; ứng dụng chưa tự xác nhận tiền đã vào tài khoản. Chỉ quản trị viên mới đánh dấu đơn đã thanh toán sau khi đối soát.

### 4. Chạy ứng dụng trên Máy tính macOS (Desktop)
```bash
flutter run -d macos
```

### 5. Chạy ứng dụng trên Thiết bị / Máy ảo Android
```bash
flutter run -d android
```

### 6. Kiểm tra mã nguồn và Test
```bash
flutter analyze  # Kết quả: No issues found!
flutter test     # Kết quả: All tests passed!
```

---

## V. KỊCH BẢN DEMO ĐẠT ĐIỂM TỐI ĐA (10/10) CHO BUỔI VẤN ĐÁP

### Bước 1: Giới thiệu kiến trúc và vai trò (1 phút)
- Giới thiệu 4 tác nhân của hệ thống: **Người tiêu dùng (KH)**, **Nông hộ (NSX)**, **Kho hàng (NCC)** và **Quản trị viên (Admin)**.

### Bước 2: Demo luồng mua hàng và thanh toán VietQR (Khách hàng) (2 phút)
1. Tại giao diện **Người tiêu dùng**, tìm kiếm sản phẩm hoặc lọc theo chuẩn `VietGAP`, `GlobalGAP`.
2. Bấm vào sản phẩm *"Cà chua bi Ruby Dalat GAP"*, xem chi tiết và bấm **"Xem chuỗi"** để mở màn hình **Truy xuất nguồn gốc**.
3. Bấm **"Thêm vào giỏ"**, mở Giỏ hàng và bấm **"Tiến hành đặt hàng"**.
4. Chọn phương thức thanh toán **"Chuyển khoản VietQR Napas 247"**.
5. Hộp thoại **VietQR** hiện lên với mã QR động thật của ngân hàng MB, đúng số tiền và nội dung đơn hàng.
6. Bấm **"Mô phỏng: Đã chuyển tiền thành công"** → Đơn hàng được tạo và lưu trữ realtime.

### Bước 3: Demo tính năng quét mã QR truy xuất nguồn gốc (2 phút)
1. Nhấn vào biểu tượng **Mã QR** trên thanh AppBar.
2. Trình quét Camera kích hoạt mượt mà; nếu đang demo trên Web/Laptop, bấm vào một trong các **mã mẫu thử nghiệm** (`BATCH-DL-2026-001`, `BATCH-MC-2026-002`, `BATCH-BT-2026-003`).
3. Màn hình **Hồ sơ truy xuất chuỗi cung ứng** hiển thị ngay lập tức (<1.5 giây):
   - Số giấy phép VietGAP, tên trạm kiểm định KCS, kết quả phân tích dư lượng BVTV 0.0 mg/kg.
   - **Chuỗi hành trình 5 bước** từ gieo hạt, kiểm tra ruộng, thu hoạch, lưu kho lạnh đến vận chuyển.

### Bước 4: Demo Kênh Nông hộ và Kênh Kho hàng (1.5 phút)
1. Chuyển sang vai trò **NSX**: Xem danh sách các lô hàng, bấm **"Tạo lô hàng & Sinh mã QR"** để tạo một lô hàng mới với tiêu chuẩn chứng nhận và sản lượng thu hoạch.
2. Chuyển sang vai trò **NCC**: Xem bảng tồn kho, bấm các nút điều chỉnh số lượng tồn kho `+20` / `-10`, chuyển sang tab **Điều phối xuất kho** và bấm **"Chuyển sang: Đang đóng gói / Đang giao"** để chứng minh máy trạng thái hoạt động chính xác.

### Bước 5: Demo Kênh Quản trị và Bảng EVM (Môn Quản trị dự án) (2 phút)
1. Chuyển sang vai trò **Admin**:
   - Tab 1: Xem biểu đồ phân bổ trạng thái đơn hàng và KPI doanh thu.
   - Tab 2: Mở **Quản trị dự án EVM**. Giảng viên sẽ thấy toàn bộ các chỉ số trong **Chương 4 Báo cáo** ($BAC = \$4.126$, $PV = \$2.650$, $EV = \$2.307,20$, $CPI = 1.00$, $SPI = 0.87 \rightarrow 1.00$) cùng bảng phân công đóng góp **25%** của 4 thành viên (Thái, Toàn, Thịnh, Tâm).
2. Trình bày lý do kỹ thuật: *Việc chuyển đổi sang Flutter + Firebase đã giúp nhóm khắc phục lỗi native module máy ảnh, nén tiến độ và đưa chỉ số SPI hồi phục về mức kỳ vọng, hoàn thành đúng hạn 27/11/2026.*

---
*Chúc nhóm bảo vệ thành công rực rỡ và đạt điểm số cao nhất cho cả 2 môn học!*

## Xác thực email và mật khẩu bằng OTP trên Firebase Spark

Ứng dụng dùng Firebase Authentication cho đăng ký, đăng nhập và mật khẩu. API trong `backend/` chạy trên Vercel Hobby tạo OTP 6 chữ số, gửi qua EmailJS và xác minh ở máy chủ. OTP hết hạn sau 5 phút, tối đa 5 lần nhập sai và chỉ gửi lại sau 60 giây. Mã OTP và khóa gửi thư không được trả về ứng dụng. Người dùng có thể tự đăng ký với vai trò khách hàng, nhà sản xuất hoặc nhà cung cấp; tài khoản quản trị phải được cấp riêng bằng Firebase Admin SDK.

### Thiết lập miễn phí

1. Trong Firebase Authentication của dự án `dnt-q-90cae`, bật **Email/Password**. Giữ nguyên gói **Spark**.
2. Tạo tài khoản EmailJS miễn phí, kết nối một tài khoản Gmail tại **Email Services**, và tạo template OTP. Đặt người nhận là `{{to_email}}`; nội dung cần có `{{otp_code}}`, `{{purpose}}` và `{{expires_minutes}}`. Trong Account → Security, bật dùng Private Key cho API từ máy chủ. Ghi lại Service ID, Template ID, Public Key và Private Key. Không đưa khóa vào Git hoặc ứng dụng Flutter.
3. Trong Firebase Console → Project settings → Service accounts, tạo private key cho Firebase Admin SDK. Giữ file JSON này riêng tư, không thêm vào repository.
4. Tạo dự án Vercel Hobby cho mục đích học tập, chọn thư mục gốc **backend**. Trong Settings → Environment Variables, tạo các biến sau cho Production dưới dạng Secret:

   - `FIREBASE_SERVICE_ACCOUNT_JSON`: toàn bộ nội dung file JSON ở bước 3.
   - `OTP_HMAC_KEY`: chuỗi ngẫu nhiên dài ít nhất 32 ký tự (có thể tạo bằng `openssl rand -hex 32`).
   - `EMAILJS_SERVICE_ID`, `EMAILJS_TEMPLATE_ID`, `EMAILJS_PUBLIC_KEY`, `EMAILJS_PRIVATE_KEY`: các giá trị ở bước 2.

   Triển khai Vercel, ghi lại URL production, ví dụ `https://freshfarm-otp.vercel.app`. Nếu thay đổi biến môi trường, triển khai lại.
5. Từ thư mục gốc dự án, triển khai quy tắc Firestore (Firebase Spark hỗ trợ bước này):

   ```sh
   firebase login
   firebase deploy --only firestore:rules --project dnt-q-90cae
   ```

6. Chạy hoặc build Flutter với URL API của bạn (thêm `/api` ở cuối):

   ```sh
   flutter run -d chrome --dart-define=OTP_API_BASE_URL=https://freshfarm-otp.vercel.app/api
   flutter build web --dart-define=OTP_API_BASE_URL=https://freshfarm-otp.vercel.app/api
   ```

   Thay URL ví dụ bằng URL Vercel thật. Android dùng cùng `--dart-define`. Nếu thiếu URL, ứng dụng báo lỗi cấu hình thay vì hiển thị OTP giả.

Sau khi triển khai, thử đăng ký bằng email thật, nhận OTP, đăng nhập, quên mật khẩu và xác nhận mật khẩu cũ không còn dùng được. Tài khoản miễn phí EmailJS hiện có giới hạn gửi thư theo tháng và Gmail phù hợp cho thử nghiệm hoặc lưu lượng thấp. API không thể được kiểm tra với hộp thư thật cho đến khi các tài khoản và biến môi trường trên được cấu hình.

Hồ sơ cũ có `passwordHash` trong Firestore cần được dọn bằng Admin SDK sau khi xác nhận các tài khoản đã di chuyển; phiên bản mới không tạo hoặc đọc trường này. Quy tắc Firestore mới chặn truy cập OTP và chỉ cho chủ tài khoản đọc hồ sơ của mình. Quyền truy cập các collection sản phẩm, đơn hàng, lô hàng, nông trại và chat vẫn theo chính sách hiện có; cần rà soát riêng trước khi vận hành công khai.



### Tạo thêm tài khoản thử vai trò

Có thể tạo bốn tài khoản Firebase Auth đã xác minh sẵn để thử các màn hình `customer`, `farmer`, `supplier`, `admin`. Email của chúng dùng miền dành riêng cho ví dụ `example.com`, nên **không nhận OTP**; dùng một email thật khi kiểm thử đăng ký và quên mật khẩu.

1. Trong Firebase Console → Project settings → Service accounts, tải khóa JSON của dự án `dnt-q-90cae`. Lưu file **ngoài repository** và không gửi khóa qua chat.
2. Mở terminal tại thư mục gốc dự án, đặt đường dẫn khóa cho phiên terminal hiện tại rồi chạy script:

   ```sh
   export GOOGLE_APPLICATION_CREDENTIALS="/duong/dan/ngoai/repository/service-account.json"
   npm ci --prefix backend
   node backend/scripts/create_test_accounts.js
   ```

3. Script in bốn email và mật khẩu mạnh, khác nhau; lưu lại ở nơi riêng tư. Chỉ khi script báo `Đã tạo 4 tài khoản thử nghiệm trong Firebase` thì các thông tin đó mới đăng nhập được. Xóa các tài khoản thử nghiệm khỏi Firebase Authentication và collection `users` sau khi kiểm thử xong.

### Kiểm tra kho vận và chat đơn hàng

- Đăng ký vai trò **Nhà cung cấp (Kho vận)** bằng email thật, nhập OTP. Tài khoản ở màn hình chờ phê duyệt và chưa có quyền kho vận.
- Đăng nhập tài khoản admin đã được cấp. Trong **Người dùng & Phân quyền**, tìm tài khoản kho vận vừa xác minh, mở menu ba chấm và chọn **Phê duyệt nhân sự**. Tài khoản kho vận sẽ tự chuyển vào màn hình quản lý khi được duyệt.
- Mở hai phiên trình duyệt riêng biệt: khách hàng vào **Lịch sử đơn hàng → Chat với nhà cung cấp**; kho vận vào **Đơn hàng → Trả lời khách hàng** của cùng mã đơn. Gửi tin nhắn từ mỗi phía và kiểm tra phía còn lại nhận được.
- Nếu chat báo `permission-denied`, kiểm tra Firestore rules đã triển khai, `users/{uid}` của khách có `role: customer`, tài khoản kho vận có `role: supplier`, `emailVerified: true`, `staffApproved: true`, và `orders/{orderId}.userId` là UID khách.
- Nền bản đồ cần truy cập được `tile.openstreetmap.org`. Điểm kho, xe và địa chỉ hiện là vị trí minh họa; muốn theo dõi xe thực tế phải tích hợp dữ liệu vị trí từ đơn vị vận chuyển hoặc ứng dụng tài xế.
