# Tiến độ Smart Jars

Claude Code: đọc file này đầu mỗi phiên, cập nhật cuối mỗi phase (đã xong gì, quyết định mới, việc còn treo).

| Phase | Nội dung | Trạng thái |
| --- | --- | --- |
| 0 | Chuẩn bị máy, Firebase, Render, dự án, kit | xong |
| 1 | Nền móng + Backend Express đã deploy + Đăng nhập | xong |
| 2 | Ví và hũ (API + màn hình) | xong |
| 3 | Ngân hàng, Nạp/Rút, Lịch sử | xong |
| 4 | Chuyển tiền, QR, Thông báo, Tìm kiếm | xong |
| 5 | Quản lý hóa đơn (OCR) | xong |
| 6 | Cài đặt, Skin, phần còn lại | xong |
| 6b | Quên mật khẩu (OTP SMS giả lập) | xong |
| 7 | Hoàn thiện, Swagger + Postman, đóng gói APK | đang làm (commit 1/4: release build) |

## Quyết định đã chốt
- Backend: Node.js + Express + TypeScript, chạy trên Render (Web Service, gói Free); database Firebase Firestore.
- App không truy cập Firestore trực tiếp; đăng nhập bằng Firebase Auth, gọi API kèm ID token.
- State: Riverpod. Giảng viên không bắt buộc Provider.
- Đã thử tạo Web Service Free trên Render ngày 19/11/2026: thành công, không bị đòi thẻ.
- Firebase project: `smart-jars-a9c13`. Backend đã deploy: `https://smart-jars-api-onrender-com.onrender.com`
  (API_BASE_URL = `https://smart-jars-api-onrender-com.onrender.com/api/v1`).
- `POST /users` dùng `db.runTransaction` (cần đọc để kiểm tra SĐT trùng → `409 phone_taken`); gọi lại trả 200 hồ sơ cũ.
- **Định danh = SĐT (Phase 1b, 21/11/2026).** Firebase Auth dùng email nội bộ `<SĐT>@smartjars.example.com`
  (`example.com` là tên miền IANA dành riêng; đã thử Firebase thật chấp nhận). Email thật chỉ là thông tin hồ sơ.
  Đăng nhập: SĐT + mật khẩu; sai số / sai mật khẩu / tài khoản không có hồ sơ đều báo chung `invalid_credentials`.
- **OTP giả lập:** `POST /auth/otp/request` + `/auth/otp/verify` (không cần token), `SmsGateway` + `MockSmsGateway`
  (trả `demoCode`). Mã 6 số, băm sha256 + salt, hạn 5 phút, tối đa 5 lần sai, gửi lại sau 30 giây; xác minh có hạn 10 phút.
  `POST /users {displayName, phone, email}` chỉ tạo khi token khớp email nội bộ của SĐT (`403 phone_mismatch`) và SĐT đã
  xác minh (`403 phone_not_verified`); tạo xong xóa `phoneVerifications/{SĐT}`. Mã 429: `otp_resend_too_soon`
  (header `Retry-After`), `otp_too_many_attempts`. Xin mã cho SĐT đã đăng ký → `409 phone_taken` (chỉ lộ ở bước đăng ký).
- App hiện mã OTP demo bằng hộp thoại "Mã OTP giả lập (demo)" (chưa dùng thông báo cục bộ — để Phase 4).
  Quay lại sửa form với cùng SĐT khi mã còn hạn → dùng lại mã cũ (không xin mã mới).
- Backend: `createApp({ clock, smsGateway })` cho phép test giả thời gian / gateway. Script `npm run reset-dev` xóa mọi user
  Auth + `users`, `accounts`, `phoneVerifications` (phải gõ project id). Dữ liệu thử Phase 1 đã được xóa bằng script này.
- Backend dùng TypeScript ~6.0 (typescript-eslint chưa hỗ trợ TS 7) và firebase-admin 13 (bản 14 cần Node ≥ 22.12,
  máy dev đang Node 22.11). Nâng Node thì có thể lên firebase-admin 14 (hết cảnh báo `uuid` moderate của npm audit).
- `npm test` chạy `firebase emulators:exec` (Auth + Firestore emulator, project `demo-smartjars`), cần firebase CLI global + Java.
- Flutter 3.50 đánh dấu `package:flutter/material.dart` deprecated (thay bằng `material_ui`). Quyết định: **giữ
  flutter/material**, mỗi file UI có `// ignore_for_file: deprecated_member_use`. Không thêm `material_ui`.
- Android: compileSdk 37 (flutter_local_notifications), minSdk 23 (mobile_scanner), bật core library desugaring,
  `kotlin.incremental=false` trong `android/gradle.properties` (project ở ổ D:, pub cache ở ổ C: gây lỗi cache Kotlin).
- Router chỉ tin `sessionProvider` (unknown / signedOut / signedIn), không tin trực tiếp Firebase auth stream:
  signedIn = có Firebase user **và** hồ sơ backend. Đăng ký lỗi ở `POST /users` → xóa tài khoản Firebase vừa tạo.
  Email đã có trên Firebase nhưng chưa có hồ sơ → đăng ký lại đúng mật khẩu sẽ tạo tiếp hồ sơ.
- Hũ mặc định: icon là khóa chuỗi (`essentials`, `emergency`, `travel`, `shopping`, `education`, `invest`), color là `#RRGGBB`.
- SPEC mục 8 ghi OCR "qua Firebase AI Logic" — lệch CLAUDE.md; theo CLAUDE.md (Gemini gọi từ backend `receipt_ai`).

## Phase 1 — đã xong
- Backend: `GET /health`, `POST /users`, `GET|PATCH /users/me`, `GET /accounts/{accountNo}`, Swagger `/docs` (+ `/docs.json`),
  middleware xác minh ID token, lỗi JSON `{error, message}`; 28 test vitest + supertest trên emulator.
- `firestore.rules` chặn mọi truy cập; `firebase.json` (emulator), `.firebaserc`.
- Flutter: skin Classic/Midnight (`JarsColors`), cỡ chữ, go_router + StatefulShellRoute 5 tab (placeholder),
  `ApiClient` (token, timeout 70 s, tự refresh token khi `token_expired`), Splash đánh thức máy chủ,
  Đăng nhập / Đăng ký, Trang chủ tạm (số dư ví, số tài khoản), Cài đặt tạm (skin, cỡ chữ, đăng xuất);
  `core/` money_format, amount_suggest, validators, strings; 72 test.
- Postman: `postman/SmartJars.postman_collection.json` (biến `baseUrl`, `idToken`).

## Phase 1b — Đăng nhập bằng SĐT + OTP giả lập — đã xong
- Backend: endpoint OTP, ràng buộc mới của `POST /users`, Swagger + Postman (request OTP tự lưu `otpCode`); 49 test.
- Flutter: Đăng nhập SĐT + mật khẩu; Đăng ký (họ tên, SĐT, email, mật khẩu) → hộp thoại mã demo → màn Xác minh OTP
  (`/register/otp`: 6 số, tự xác minh khi đủ 6 số, đếm ngược 30 giây gửi lại, lỗi tiếng Việt) → tạo tài khoản → Trang chủ.
  `RegistrationController` giữ bản nháp; `OtpRepository`; 94 test.
- Tài liệu: SPEC mục Làm rõ 1, CLAUDE.md (endpoint P1, `phoneVerifications`, mã 403/429, luồng đăng ký).

## Phase 2 — Ví và hũ — đã xong (21/11/2026)
### Backend
- Endpoint: `GET|POST /jars`, `PATCH|DELETE /jars/{id}`, `POST /jars/transfers`, `POST /expenses`; Swagger + Postman
  (thư mục Jars, Expenses; biến `jarId`, `jarId2`); 104 test (thêm test hũ, chuyển hũ, chi tiêu, tx_code, money).
- **Chuyển hũ gồm cả Ví**: `from`/`to` là `{kind:'wallet'}` hoặc `{kind:'jar', id}` (Ví→hũ, hũ→hũ, hũ→Ví);
  nguồn = đích → `400 same_source_target`. Transaction `jarTransfer`, `direction: internal`.
- **Chi tiêu chỉ từ hũ** (`jarId`), danh mục mã tiếng Anh `food, transport, shopping, bills, entertainment, health,
  education, other`; `spentAt` (tùy chọn, không ở tương lai quá 5 phút) thành `createdAt` của transaction; `code` theo ngày ghi.
- `title`, `source/target.label`, nội dung notification là dữ liệu tiếng Việt do backend sinh ("Chuyển từ Ví sang hũ Du lịch",
  "Chi tiêu Ăn uống"); label Ví = "Ví", label hũ = tên hũ; chi tiêu có `target {kind:'merchant', label: <danh mục>}`.
- Hũ: tên 1–30 ký tự, trùng tên (không phân biệt hoa thường) → `409 jar_name_taken`; icon thuộc `JAR_ICONS`
  (6 khóa mặc định + `home, health, gift, car, pet, other`); màu `#RRGGBB` (lưu chữ hoa); hũ mới `order = max+1`;
  xóa hũ còn tiền → `409 jar_not_empty`. Id trong đường dẫn/body phải khớp `^[A-Za-z0-9_-]{1,128}$`.
- Mỗi thao tác tiền: `db.runTransaction` đọc số dư → kiểm tra → ghi số dư (giá trị tuyệt đối, không `increment`) +
  transaction + notification (`services/ledger.ts` `writeTransactionAndNotification`). Số tiền tối đa 1.000 tỷ (`MAX_AMOUNT`).
- **Tiền thử:** `npm run seed -- <SĐT> <số tiền>` (trong `backend/`, gõ project id để xác nhận) cộng Ví + ghi transaction
  `topup` "Tiền thử (seed)". Dùng để thử hũ trước khi có Nạp tiền (Phase 3).

### App (Flutter)
- Trang chủ: `BalanceCard` (icon mắt ẩn/hiện, lưu prefs `home.balanceHidden`), `QuickActionGrid` (Quản lý hũ → tab Hũ,
  Chuyển hũ, Ghi nhận chi tiêu; Nạp/Rút (mở màn thật từ Phase 3), Nhận tiền → "Sắp ra mắt" tới Phase 4), khối "Chuyển tiền" (4 mục "Sắp ra mắt"),
  kéo xuống tải lại hồ sơ.
- Quản lý hũ: tổng tiền trong hũ, pie chart fl_chart (hũ có số dư > 0, màu của hũ, chú thích %), danh sách `JarTile`,
  bottom sheet thêm/sửa/xóa (`jar_form_sheet.dart`: tên, 12 icon, 10 màu `jarColorPalette`, công tắc tiết kiệm; lỗi server
  hiện ngay trong sheet), xác nhận xóa bằng `showConfirmSheet`.
- Route ngoài shell (không bottom nav): `/jar-transfer`, `/expense`, `/result` (extra = `MoneyTransaction`; thiếu extra →
  về Trang chủ). Chuyển hũ / chi tiêu xong → `reloadBalances` (invalidate `jarsProvider` + `refreshProfile`) →
  `pushReplacement` màn kết quả.
- Chi tiêu: ngày hôm nay → không gửi `spentAt`; ngày khác → 12:00 giờ máy (`spentAtFor`); chọn tối đa 1 năm trước.
- Data: `Jar`, `MoneyTransaction` + `TxParty` (dùng lại cho Lịch sử Phase 3), `TransferEndpoint` (sealed: `WalletEndpoint`,
  `JarEndpoint`), `JarRepository`, `ExpenseRepository`; `SessionController.refreshProfile()` (số dư Ví lấy từ session).
- Shared widgets mới: `AmountField` (+ `ThousandsInputFormatter`), `SourcePicker` (+ `endpointBalance`), `JarAvatar`
  (`jar_avatar.dart`), `JarTile`, `BalanceCard`, `ConfirmSheet`, `ResultScreen`, `snack.dart` (`showSnack`, `showComingSoon`).
- `core/jar_style.dart`: `jarIconKeys` (khớp backend), `jarColorPalette`, `expenseCategories`, `colorFromHex`. Màu hũ là
  dữ liệu người dùng (không phải màu theme) nên widget dùng `Color(colorFromHex(...))`.
- Riverpod 3 tự retry provider lỗi → test container dùng `retry: (_, _) => null` để lỗi thành `AsyncError`.
- `jarsProvider` không autoDispose: chỉ tải lại khi kéo xuống, sau thao tác tiền hoặc sau thêm/sửa/xóa.
- 135 test (thêm repository, model, validators, jar_style, controller, `AmountField`, smoke test các màn).

## Phase 3 — Ngân hàng, Nạp/Rút, Lịch sử — đã xong (22/11/2026)
### Backend
- Endpoint: `GET|POST /linked-banks`, `DELETE /linked-banks/{id}`, `POST /topups`, `POST /withdrawals`,
  `GET /transactions?month=YYYY-MM`, `GET /transactions/{id}`; Swagger + Postman (thư mục Linked banks,
  Top-ups & withdrawals, Transactions; biến `linkedBankId`, `txId`); 153 test.
- **Thẻ liên kết:** body `{bankBin (6 số), bankShortName, logo? (https), accountNumber (6–19 số), holderName}`. Chỉ lưu
  `accountMasked = ****<4 số cuối>`, tên chủ thẻ chữ hoa. Doc id = sha256(`bankBin:accountNumber`) 20 ký tự hex → trùng
  → `409 bank_already_linked`; tối đa 10 thẻ (`409 linked_bank_limit`); xóa không có → `404 linked_bank_not_found`.
- **Ngân hàng giả lập:** `services/bank_gateway.ts` (`BankGateway`, `MockBankGateway`, `BANK_TX_LIMIT = 50.000.000`,
  trễ 1000–2000 ms), inject qua `createApp({ bankGateway })`; test dùng `instantBank()` (không trễ, ghi lại request).
- **Nạp/Rút:** gọi ngân hàng **trước** Firestore transaction (không giữ transaction 1–2 giây), rồi một `db.runTransaction`
  đọc lại user + thẻ + Ví/hũ và ghi. Bị từ chối → 201 với transaction `status: failed`, `failureReason: bank_limit_exceeded`,
  số dư không đổi, vẫn có notification. Trường mới `failureReason` (null nếu không failed) trong transaction.
  Nạp: vào Ví hoặc bất kỳ hũ. Rút: từ Ví hoặc **hũ tiết kiệm** (hũ thường → `400 jar_not_savings`); thiếu tiền →
  `400 insufficient_balance`; hai lỗi này trả trước khi gọi ngân hàng và không ghi gì (số dư được kiểm tra lại trong transaction).
  Label thẻ trong transaction: `"Vietcombank ****6789"`; title "Nạp tiền vào hũ Du lịch từ Vietcombank", "Rút tiền từ Ví về Vietcombank".
- **Lịch sử:** tháng theo giờ Việt Nam (UTC+7); thiếu `month` → tháng hiện tại. Trả `{month, totalSpent, previousMonth,
  previousTotalSpent, changePercent, items}` (items mới nhất trước; `changePercent` 1 chữ số thập phân, null khi tháng trước 0).
  **Tổng chi** = giao dịch `success` có type `expense, p2pOut, bankTransfer, phoneTopup` (`SPENDING_TYPES`); không tính
  `withdraw`, `jarTransfer`. Chỉ dùng index đơn trường (`createdAt`), lọc trong bộ nhớ → không cần composite index.
- `services/wallet_or_jar.ts`: `endpointSchema`, `sideFromSnapshot` dùng chung cho chuyển hũ và nạp/rút.
- `npm run seed` giờ ghi rõ **DEV ONLY** (tiền thật vào qua `POST /topups`).
- SPEC mục Làm rõ 5 và 10 đã ghi hai quyết định trên.

### App (Flutter) — xong (22/11/2026)
- **Ngân hàng VietQR:** `BankApiService` gọi thẳng `https://api.vietqr.io/v2/banks` từ app (không qua backend). Response
  `{code:"00", desc, data:[...]}`, app dùng `bin, code, shortName, name, logo` (`parseVietQrBanks`, sắp theo shortName).
  Thứ tự: cache prefs (`banks.cacheJson`, `banks.cachedAtMs`) còn hạn 7 ngày → mạng (timeout 15 s, lưu cache) → cache cũ →
  `assets/banks_fallback.json` (nguyên văn response thật 21/11/2026, 76 ngân hàng). Logo `Image.network` từ CDN VietQR, offline → icon.
- **Thanh toán và liên kết** (Cài đặt → mục mới; route `/linked-banks`, `/linked-banks/new` pop trả `LinkedBank`):
  danh sách thẻ, hủy liên kết qua `showConfirmSheet`; màn liên kết: tìm ngân hàng (tên/mã/BIN) → số TK/thẻ (6–19 số)
  + tên chủ TK (điền sẵn tên hồ sơ, chữ hoa).
- **Nạp/Rút** (`/topup-withdraw`, `?tab=withdraw` mở tab Rút; nút Trang chủ đã mở màn thật): SegmentedButton Ứng dụng | Hũ
  (rút: Hũ tiết kiệm, chỉ liệt kê `isSavings`), `AmountField`, `LinkedBankPicker` (chưa có thẻ → nút liên kết, liên kết xong tự chọn).
  Xác nhận → `ConfirmSheet` → API → `reloadBalances` → `ResultScreen` (failed hiện "Lý do"). App **không** chặn > 50.000.000 đ
  (để thấy luồng Thất bại), chỉ có dòng ghi chú hạn mức; rút có kiểm tra số dư ở app.
- **Lịch sử** (tab): `historyProvider` (không gửi `month`, backend tính giờ VN); thẻ "Tổng quan tháng N" (Tổng chi, % so tháng
  trước: tăng chi màu `danger` ▲, giảm màu `success` ▼, null → "Chưa có chi tiêu tháng trước"), danh sách `TransactionTile`
  (failed bị gạch + StatusTag). Tải lại khi chọn tab (`MainShell` là ConsumerWidget), kéo xuống, và trong `reloadBalances`.
- **Chi tiết giao dịch** `/transactions/:id` (`extra` = giao dịch từ danh sách để hiện ngay, rồi thay bằng `GET /transactions/{id}`).
  Chưa có khối Giá gốc/Đơn hàng (Phase 5) và nút "Yêu cầu hoàn/hủy" (Phase 6).
- Data: `Bank`, `LinkedBank` (`label` = "Vietcombank ****6789"), `TransactionHistory`, `MoneyTransaction.failureReason`/`isFailed`;
  `LinkedBankRepository`, `BankTransferRepository`, `TransactionRepository`. Core: `tx_format.dart` (`signedMoney`, `formatPercent`),
  validators `bankAccountNumber`, `holderName`. Shared widgets mới: `StatusTag`, `InfoRow`, `TransactionTile`, `BankLogo`,
  `LinkedBankPicker`.
- 174 test (thêm parser + `BankApiService` cache/fallback + asset thật, 3 repository, controller, smoke test các màn Phase 3).

## Phase 4 — Chuyển tiền, QR, Thông báo, Tìm kiếm
### Backend — xong (22/11/2026)
- Endpoint: `POST /transfers`, `GET /notifications?limit=` (mặc định 50, tối đa 100 → `{unreadCount, items}`, mới nhất
  trước; `unreadCount` đếm toàn bộ chưa đọc bằng `count()`), `POST /notifications/read-all` (`{updated}`, lô ≤ 500),
  `POST /notifications/{id}/read` (không phải của mình → `404 notification_not_found`); Swagger + Postman (thư mục
  Transfers, Notifications; biến `recipientAccountNo`, `notificationId`); 186 test.
- **Chuyển tiền** (`services/transfer_service.ts`): body `{from, to, amount, note?}`.
  `from`: `{kind:'wallet'}` | `{kind:'jar', id}` (chỉ hũ tiết kiệm, hũ thường → `400 jar_not_savings`) |
  `{kind:'bank', linkedBankId}` (thẻ liên kết; số dư app không đổi). `to`: `{kind:'user', accountNo}` (tra
  `accounts/{SĐT}` → uid; không có → `404 account_not_found`; chính mình → `400 self_transfer`; tiền vào Ví người nhận) |
  `{kind:'bank', bankBin, bankShortName, accountNumber, holderName}` (chỉ giữ 4 số cuối: label `BIDV ****0123`, tên chủ TK chữ hoa).
- Ví/hũ → user: không qua ngân hàng, không có hạn mức. Có ngân hàng (nguồn thẻ hoặc đích ngân hàng): gọi `BankGateway`
  (kind mới `transfer`) trước transaction; bị từ chối → 201 `failed` chỉ ghi cho người gửi. Lỗi 400/404 trả trước khi gọi
  ngân hàng, không ghi gì. Số dư kiểm tra lại trong transaction (giới hạn đã biết ghi ở SPEC Làm rõ 14).
- Thành công tới user: `p2pOut` người gửi (target `{kind:'user', id: SĐT, label: tên}`, thông báo "Chuyển tiền thành công"),
  `p2pIn` người nhận (source `{kind:'user', id: SĐT người gửi, label: tên}`, target Ví, thông báo "Nhận tiền" —
  "Bạn nhận 200.000 đ từ Nguyễn Văn A (0912345678). Lời nhắn: …"). Title: "Chuyển tiền đến <tên>", "Nhận tiền từ <tên>",
  "Chuyển tiền đến <CHỦ TK> (<ngân hàng>)".
- `checkWithdrawable`, `REJECT_TEXT` export từ `bank_transfer_service.ts` để dùng chung.
- **Tìm giao dịch** `GET /transactions/search?q=&limit=` (thêm 22/11/2026): `q` 1–100 ký tự, `limit` mặc định 50, tối đa 200 →
  `{query, items}` mới nhất trước, trên **toàn bộ lịch sử**. Khớp `title, note, code, source.label, target.label` không phân
  biệt hoa thường và dấu (`services/search_text.ts` `normalizeSearch`: NFD bỏ dấu, `đ→d`); `q` là số ("200.000") còn khớp
  số tiền chứa dãy số đó. Firestore không có full-text nên đọc theo trang 500 doc và lọc trong bộ nhớ, quét tối đa 5.000 giao dịch
  mới nhất (`MAX_SEARCH_SCAN`) — mỗi lần tìm tốn lượt đọc, app phải hạn chế gọi. Route đăng ký trước `/transactions/:id`. 203 test.
- Test có: A→B và B→A đồng thời (tổng tiền không đổi), hai lệnh cùng nguồn đồng thời (không âm), tra người nhận bằng SĐT thật.

### App (Flutter) — xong (22/11/2026), đã thử trên điện thoại
- **Package mới:** `gal` (lưu ảnh QR vào Thư viện ảnh, album "Smart Jars"); đã thêm vào danh sách stack trong CLAUDE.md.
- **Manifest chính:** `CAMERA` (+ `uses-feature camera required=false`), `POST_NOTIFICATIONS`,
  `WRITE_EXTERNAL_STORAGE maxSdkVersion=28` (gal trên Android ≤ 9).
- **Chuyển tiền** `/transfer` (`?acc=`, `?bankBin=`, `?to=bank`; `Routes.transferTo(...)`): SegmentedButton Smart Jars | Ngân hàng.
  Smart Jars: ô STK (chỉ số, tối đa 10) + nút **Dán** (`accountFromText`: nhận link QR, số có dấu cách/chấm, `+84`); đủ 10 số →
  `recipientProvider` (`GET /accounts/{STK}`) hiện tên; số của mình báo ngay, không gọi API; chưa có tên thì không cho xác nhận.
  Ngân hàng: chọn ngân hàng bằng bottom sheet (`showBankPickerSheet`), số TK, tên chủ TK (gửi chữ hoa).
  Nguồn: `TransferSourcePicker` — Ví (mặc định) + hũ tiết kiệm (có số dư; hũ thường không hiện) + thẻ liên kết (không số dư).
  Có hạn mức ngân hàng (đích ngân hàng hoặc nguồn thẻ) thì hiện dòng ghi chú 50 triệu. Xác nhận → `ConfirmSheet` → `POST /transfers`
  → `reloadBalances` → `ResultScreen` (failed hiện lý do).
- **Nhận tiền** `/receive`: `QrImageView(smartjars://pay?acc=<STK>)`, tên + STK (sao chép), **Tải xuống** (PNG 720 px vẽ bằng
  `QrPainter`, lưu qua `gal`), **Chia sẻ** (`share_plus`: ảnh + text có link), lịch sử nhận = `historyProvider` lọc `p2pIn` (tháng này).
  `QrExporter` qua provider để test thay bằng fake. Token màu mới `JarsColors.qrForeground/qrBackground` (QR luôn tối trên nền sáng, cả Midnight).
- **Quét QR** (tab): `MobileScanner` chỉ chạy khi `TickerMode` bật (go_router tắt TickerMode cho tab ẩn; Overlay tắt cho route bị che)
  → camera nhả khi đổi tab hoặc mở màn Chuyển tiền. Mã hợp lệ → `push(/transfer?acc=…)`; mã khác → SnackBar (tối đa 1 lần/3 giây).
  Có nút Chọn ảnh (image_picker + `analyzeImage`) và Đèn flash; bị từ chối quyền camera → hướng dẫn + Thử lại.
- **Thông báo** `/notifications`: chưa đọc nền tô + chấm + chữ đậm; bấm → mở chi tiết giao dịch + `POST /notifications/{id}/read`
  (cập nhật ngay trên màn); "Đọc tất cả". Trang chủ: icon tìm kiếm + chuông có `Badge` số chưa đọc.
- **Polling:** `NotificationPoller` (autoDispose, sống cùng `MainShell`): gọi ngay rồi mỗi 15 giây khi app ở foreground
  (`AppLifecycleListener`: onResume start, onHide stop). Lần đầu chỉ ghi nhận id; thông báo chưa đọc mới → `flutter_local_notifications`
  (kênh "Giao dịch", payload txId) + tải lại số dư/hũ/lịch sử. Lỗi mạng bỏ qua. Xin quyền thông báo (Android 13+) khi vào shell.
  Bấm thông báo hệ thống → mở `/notifications` (`main.dart` dùng `ProviderContainer` + `UncontrolledProviderScope` để init plugin).
  **Giới hạn:** không có FCM nên thông báo hệ thống chỉ hiện khi app đang mở; thông báo cho chính thao tác của mình cũng hiện.
- **Tìm kiếm** `/search`: rỗng → từ khóa gần đây (prefs `search.recent`, 10 cái, bỏ trùng không phân biệt hoa thường) + gợi ý ngân hàng
  (chip → chuyển tiền đến ngân hàng đó). Có chữ → Chức năng (danh sách tĩnh `searchFeatures`), Ngân hàng, Hũ (lọc trong app bằng
  `normalizeSearch`, không dấu), Giao dịch (`GET /transactions/search`). **Tiết kiệm lượt đọc:** `TransactionSearchController` chỉ gọi
  khi từ khóa ≥ 2 ký tự, debounce 600 ms, Enter tìm ngay, không gọi lại từ khóa vừa tìm (trừ khi lần trước lỗi).
- Trang chủ: thêm ô **Chuyển tiền**; **Nhận tiền** và **Chuyển tiền ngân hàng** mở màn thật.
- Refactor: `BankSearchList` tách từ màn liên kết thẻ (`features/linked_banks/widgets/bank_search_list.dart`), dùng chung.
- Lỗi mới dịch tiếng Việt: `self_transfer`, `notification_not_found`; `jar_not_savings` → "Chỉ dùng được Ví hoặc hũ tiết kiệm."
- 221 test (thêm `pay_qr`, `normalizeSearch`, `Routes.transferTo`, model + 3 repository, recent searches, NotificationsController,
  poller, search debounce, smoke test Trang chủ/Chuyển tiền/Nhận tiền/Thông báo/Tìm kiếm). `flutter build apk --debug` chạy được.

## Phase 5 — Quản lý hóa đơn (OCR)
### Backend — xong (22/11/2026)
- Endpoint: `POST /receipts/scan`, `POST /receipts`, `GET /receipts?month=&category=`, `GET /receipts/{id}`; Swagger (tag Receipts,
  schema `TxOrder`, `ReceiptDraft`, `CreateReceipt`, `Receipt`, `ReceiptList`) + Postman (thư mục Receipts; biến
  `receiptImageBase64` dán base64 ảnh thật, `receiptId`); 262 test.
- **Phạm vi theo CLAUDE.md/SPEC Làm rõ 8** (không chỉ scan): quét chỉ đọc; lưu = MỘT transaction (trừ hũ + `expense` có `order` +
  notification + receipt). `POST /expenses` giữ nguyên cho chi tiêu nhập tay.
- **Ảnh gửi base64 trong JSON** `{imageBase64, mimeType: image/jpeg|image/png}` (không thêm multer). Parser 6 MB riêng cho
  `/api/v1/receipts/scan` (mount trước parser 2 MB chung trong `app.ts`); ảnh ≤ 4 MB sau decode, kiểm tra chữ ký JPEG/PNG khớp
  `mimeType`; body > 6 MB → 413 `payload_too_large`. Ảnh lưu kèm hóa đơn: chỉ JPEG ≤ 300 KB (app nén ≤ 600 px).
- **Gemini** (`services/receipt_ai.ts`): `ReceiptOcr` + `GeminiReceiptOcr` (`@google/genai` 3.6.1, `models.generateContent` với
  `responseMimeType: application/json` + `responseJsonSchema` sinh từ zod bằng `z.toJSONSchema`, `temperature 0`, timeout 30 s
  bằng `AbortController`, **tắt retry** `retryOptions.attempts = 1` để không đốt hạn mức) + `MockReceiptOcr` + `UnconfiguredReceiptOcr`
  (không có `GEMINI_API_KEY` → 503). Tiêm qua `createApp({ receiptOcr })`. Model: hằng `RECEIPT_MODEL = 'gemini-3.5-flash-lite'`
  (tra tài liệu 22/11/2026: Stable, miễn phí, nhận ảnh; `gemini-2.5-flash` deprecated, chuyển hướng từ 01/12/2026), ghi đè bằng env
  tùy chọn `GEMINI_MODEL`. Test không gọi Gemini thật.
- **Chuẩn hóa kết quả** (`normalizeOcrOutput`): tiền thành số nguyên đồng (nhận cả chuỗi "120.000 đ"), âm/vô lý → null; ngày
  `YYYY-MM-DD` hợp lệ; tối đa 50 món, rawText 5000 ký tự; danh mục lạ → `other`; thiếu tổng → subtotal − discount hoặc tổng món;
  `isReceipt=false` hoặc không đọc được gì → 422 `receipt_unreadable`.
- **Mã lỗi scan:** 422 `validation_error`/`image_too_large` (không tính lượt), 422 `receipt_unreadable`, 429 `ocr_rate_limited`
  (+ `Retry-After`), 503 `ocr_quota_exceeded` (Gemini 429/RESOURCE_EXHAUSTED), 503 `ocr_unavailable`, 504 `ocr_timeout`.
- **Giới hạn tần suất:** mỗi user 1 lần / 5 giây, 30 lần / ngày giờ VN; đếm trong `users/{uid}/meta/ocrUsage {day, count, lastAt}`
  bằng `runTransaction` (bền qua lần Render ngủ). Lượt bị tính khi đã qua kiểm tra ảnh (kể cả Gemini lỗi — vẫn tốn hạn mức).
- **Log:** không bao giờ ghi ảnh/rawText; lỗi Gemini chỉ log `status` + `reason` (có test kiểm tra).
- **`order` trong transaction** (`ledger.ts` `TxOrder`): `{originalPrice, discount, service, orderCode, description}`; giao dịch khác
  `order: null`. Hóa đơn: title "Thanh toán <cửa hàng>", target `{kind:'merchant', label: cửa hàng}`, `originalPrice` = subtotal
  (không có → total + discount), `service` = nhãn danh mục, `description` = "Món x2, …", `orderCode` null.
- **Ngày hóa đơn cũ:** transaction ghi 12:00 giờ VN của ngày trên hóa đơn (hôm nay → giờ thật), hũ bị trừ ngay → số liệu tháng cũ
  đổi (đã ghi SPEC Làm rõ 8). Ngày ở tương lai → 422.
- Danh sách tháng: range đơn trường trên `purchasedAt` (không cần composite index), `select` bỏ `imageBase64`/`rawText` (doc lưu
  thêm `hasImage`), sắp ngày mua giảm dần rồi `createdAt`; `byCategory` đủ 8 danh mục tính trên cả tháng (trước khi lọc).
- `npm run dev` tự nạp `backend/.env` (`src/config/load_env_file.ts`) → thử Gemini thật ở local; `.env.example` thêm `GEMINI_MODEL`.
- **DEV ONLY `npm run ocr:try -- <ảnh .jpg/.jpeg/.png>`** (`scripts/ocr_try.ts`): nạp `backend/.env`, kiểm tra ảnh như endpoint
  scan (`decodeImage`, ≤ 4 MB, chữ ký JPEG/PNG), gọi thẳng `GeminiReceiptOcr` (model `GEMINI_MODEL` hoặc `RECEIPT_MODEL`) — không
  qua server, không cần token, không ghi Firestore, không qua giới hạn 5 giây/30 lần (mỗi lần chạy vẫn tốn 1 lượt Gemini). In
  `ReceiptDraft` (JSON) hoặc `OCR error: quota|unavailable|timeout|unreadable`; không bao giờ in ảnh. Mã thoát: 0 đọc được,
  1 sai cách dùng / thiếu `GEMINI_API_KEY` / ảnh bị từ chối / không đọc được file, 2 lỗi OCR.

### App (Flutter) — xong (22/11/2026), đã thử trên điện thoại
- **Package mới:** `image` (thuần Dart) — thu nhỏ ảnh lưu ≤ 600 px + mã hóa JPEG q60 (dart:ui chỉ mã hóa PNG); chạy bằng `compute`.
  Ảnh quét do `image_picker` thu nhỏ lúc chọn (`maxWidth/maxHeight 1280`, `imageQuality 80`). Đã ghi vào stack CLAUDE.md.
- **Data:** `MoneyTransaction.order` (`TxOrder`); `data/models/receipt.dart` (`ReceiptItem`, `ReceiptDraft` + `.empty()`, `NewReceipt`
  (bỏ trường rỗng), `Receipt`, `ReceiptList`, `parseIsoDate`/`isoDate`, `OcrSource`); `ReceiptRepository` (scan base64 JPEG, create,
  list, get); `ApiException.retryAfter` đọc header `Retry-After` trong `ApiClient`.
- **Scanner** (đổi chữ ký trong CLAUDE.md): `ReceiptScanner.scan(ReceiptPhoto {path, bytes})` vì ML Kit cần file
  (`InputImage.fromFilePath`); `RemoteReceiptScanner`, `MlKitReceiptScanner` (Latin, đọc được tiếng Việt) + `parseReceiptText`
  (`data/services/receipt_text_parser.dart`): cửa hàng = dòng chữ có nghĩa đầu tiên (bỏ "Hóa đơn", "Đ/c", "ĐT"…), ngày dd/MM/yyyy
  hợp lệ không ở tương lai, tổng theo từ khóa ưu tiên ("Tổng thanh toán" > "Tổng cộng" > … ; bỏ "Tiền khách đưa/Tiền thừa"),
  không có → số lớn nhất; không tách món. `PhotoPicker` (bọc `ImagePicker`), `imageCompressorProvider` (test thay được).
- **Controller quét** `ReceiptScanController` (`features/receipts/providers.dart`): Idle → Reading (server, rồi "trên máy") →
  Done/Failed. **Dự phòng ML Kit** khi `ocr_unavailable`, `ocr_quota_exceeded`, `ocr_timeout`, 503/504, `network_error`, `timeout`;
  ML Kit cũng lỗi → báo lỗi server. **Không dự phòng** cho 422 (`receipt_unreadable`, `image_too_large`, `validation_error`) và
  429 (`ocr_rate_limited`, hiện "thử lại sau N giây"). **Hủy** (nút "Hủy" và nút back khi đang đọc): bỏ kết quả về trễ (đếm
  "thế hệ"), quay lại chọn ảnh — request đã gửi không dừng được, lượt quét vẫn bị tính ở backend. **Nhập tay**: draft rỗng `manual`.
- **Màn hình** (route ngoài shell, lồng dưới `/receipts`, `scan`/`review` đặt trước `:id`):
  - `/receipts/scan`: dòng nhắc "Ảnh hóa đơn được gửi tới Google Gemini để đọc." + ghi chú đọc trên máy khi mất kết nối; Chụp ảnh /
    Chọn từ thư viện / Nhập tay; đang đọc: ảnh + "Đang đọc hóa đơn…" + "Có thể mất tới 1 phút" + nút Hủy.
  - `/receipts/review` (`extra` = `ReceiptReviewArgs`, thiếu → Trang chủ): banner (đọc trên máy → cảnh báo kiểm tra kỹ); tên cửa hàng
    **bắt buộc** (null → ô trống, báo "Vui lòng nhập tên cửa hàng"); ngày = ngày đọc được, null/tương lai/quá 1 năm → hôm nay
    (`initialReceiptDate`, DatePicker không cho tương lai); hũ (`SourcePicker` có số dư, mặc định hũ đầu tiên đủ tiền, không có thì để
    trống bắt chọn); danh mục; các món sửa/thêm/xóa + "Lấy tổng các món"; tổng (`AmountField.initialValue` mới) với validator
    **"Số dư hũ không đủ"**; tạm tính/giảm giá từ draft chỉ hiển thị (gửi lên khi hợp lệ); ghi chú. Lưu: nén ảnh → `POST /receipts`
    → `reloadBalances` + invalidate `receiptsProvider` → `ResultScreen`.
  - `/receipts` (Cài đặt → **Hóa đơn**; FAB Quét hóa đơn): ‹ Tháng › (không qua tháng hiện tại), tổng tháng, `FilterChip` danh mục kèm
    số tiền (gọi lại API với `category`), danh sách → `/receipts/:id` (ảnh phóng to được, món, tạm tính/giảm giá/tổng, nguồn đọc,
    nút Xem giao dịch).
  - Ghi nhận chi tiêu: nút "Quét hóa đơn" mở màn quét. Chi tiết giao dịch: khối **Thông tin đơn hàng** (Giá gốc, Giá giảm, Dịch vụ,
    Mã đơn hàng nếu có, Mô tả) + nút Xem hóa đơn khi `order != null`; `order == null` → ẩn.
  - Tìm kiếm: nhóm **Hóa đơn (tháng này)** lọc theo tên cửa hàng/món (không dấu) trên một lần `GET /receipts` tháng hiện tại; thêm
    "Hóa đơn", "Quét hóa đơn" vào Chức năng. Hóa đơn tháng cũ tìm qua nhóm Giao dịch ("Thanh toán <cửa hàng>").
- Lỗi mới dịch tiếng Việt: `receipt_unreadable`, `image_too_large`, `payload_too_large`, `ocr_rate_limited`, `ocr_quota_exceeded`,
  `ocr_unavailable`, `ocr_timeout`, `ocr_offline_failed`, `receipt_not_found`.
- 270 test (thêm model/repository/`Retry-After`/parser/nén ảnh, controller quét gồm dự phòng + Hủy + 429, smoke test xem lại
  (merchant null, thiếu tiền, món, body gửi lên), quét, danh sách/lọc/đổi tháng/chi tiết, khối đơn hàng, tìm hóa đơn).
  `flutter build apk --debug` chạy được.
- **Sửa sau khi thử trên điện thoại (22/11/2026):**
  - Xem lại hóa đơn: tên cửa hàng trống vẫn gọi API (422) vì form dùng `ListView` dựng lười — khi cuộn xuống nút Lưu, ô Tên cửa hàng
    bị gỡ nên `Form.validate()` bỏ qua. Đổi sang `SingleChildScrollView` + `Column` (mọi ô luôn được kiểm tra) + chốt chặn tường minh
    trong `_save` (tên trim rỗng → không gọi API, cuộn lên ô có lỗi "Vui lòng nhập tên cửa hàng"). **Lưu ý cho form sau này:** form dài
    không dùng `ListView` lười.
  - `AmountField.initialValue`: không hiện chip gợi ý khi ô còn giá trị khởi tạo chưa sửa (trước đó 360.000 → gợi ý 360.000.000…);
    người dùng sửa thì gợi ý theo SPEC như cũ.
  - `S.receiptSaveError`: 422 `validation_error` của `POST /receipts` có chi tiết `"<trường>: …"` → câu tiếng Việt theo tên trường
    (vd. "Ngày mua không được sau hôm nay.", "Món thứ 3: tên món không hợp lệ."); chỉ dùng danh sách tên trường đã biết, không bao
    giờ hiện chuỗi gốc/giá trị; không có chi tiết hoặc trường lạ → "Dữ liệu không hợp lệ." như cũ.
  - 279 test (thêm test form dài cuộn khuất ô tên, 422 có/không chi tiết, chip gợi ý với `initialValue`, `receiptSaveError`).

## Phase 6 — Cài đặt, Skin, Hoàn/hủy, Nạp tiền điện thoại
Quyết định (hỏi người dùng 22/11/2026): hoàn/hủy chỉ cho chi tiêu ra ngoài trong 30 ngày, vẫn tính Tổng chi; **có làm Nạp tiền điện
thoại**; Cài đặt tài khoản = sửa tên + đổi mật khẩu (SĐT/email chỉ đọc); Cài đặt thông báo = công tắc; Thông tin chung = phiên bản là
hằng số (không thêm package).

### Backend — xong (22/11/2026)
- Endpoint: `POST /transactions/{id}/refund-request`, `POST /phone-topups`; Swagger (tag Phone top-ups, `Transaction` thêm
  `refundRequestedAt`, `refundReason`) + Postman (Transactions → "Request refund / cancellation", thư mục Phone top-ups, request
  nạp lưu `txId`); 305 test.
- **Hoàn/hủy** (`services/refund_service.ts`): MỘT `runTransaction` đọc user + giao dịch → `404 transaction_not_found` (cả khi là của
  user khác) → đã yêu cầu → `409 refund_already_requested` → type ∉ `REFUNDABLE_TYPES` (`expense, p2pOut, bankTransfer, phoneTopup`) hoặc
  status ≠ success → `400 not_refundable` → quá `REFUND_WINDOW_DAYS = 30` ngày (tính từ `createdAt`, đúng 30 ngày vẫn được) →
  `400 refund_window_expired` → ghi `status: refundRequested`, `refundRequestedAt`, `refundReason` (trim, ≤ 200, rỗng → null) +
  notification "Đã gửi yêu cầu hoàn/hủy". Không đổi số dư, không đụng `p2pIn` bên nhận. Hai yêu cầu đồng thời → một 200, một 409 (có test).
- **Tổng chi** (`transaction_query_service.ts` `COUNTED_STATUSES`): tính `success` **và** `refundRequested` (SPEC Làm rõ 10).
- **Nạp tiền điện thoại** (`services/phone_topup_service.ts`, `carriers.ts`, `phone_topup_gateway.ts`): body `{phone, amount, from}`;
  mệnh giá `TOPUP_AMOUNTS` (10k, 20k, 50k, 100k, 200k, 500k; khác → 422); nhà mạng theo đầu số `CARRIER_PREFIXES` (Vietnamobile có
  thêm **052**), không khớp → `400 unsupported_carrier`; thiếu tiền → `400 insufficient_balance` trước khi hỏi nhà mạng, không ghi gì.
  **`PhoneTopupGateway`** (interface + `MockPhoneTopupGateway`, tiêm qua `createApp({ phoneTopupGateway })` như `BankGateway`): gọi
  **trước** Firestore transaction; mock **từ chối số kết thúc bằng `0000`** → 201 `status: failed`, `failureReason: carrier_rejected`,
  không trừ tiền, notification "Nạp tiền điện thoại thất bại". Thành công: trừ Ví/hũ (kiểm tra lại số dư trong transaction),
  `phoneTopup` title "Nạp tiền điện thoại <nhà mạng>", target `{kind:'phone', id: SĐT, label: "<nhà mạng> <SĐT>"}`, `category: bills`,
  `order {originalPrice: amount, discount: 0, service, orderCode: "TU"+8 ký tự, description: "Nạp 50.000 đ cho <SĐT>"}`.
- App (lượt sau) phải dịch thêm: `not_refundable`, `refund_window_expired`, `refund_already_requested`, `unsupported_carrier`,
  `failureReason` `carrier_rejected`; bảng nhà mạng + mệnh giá giống backend ở `lib/core/carriers.dart` (có test, gồm 052).

### App (Flutter) — xong (22/11/2026), đã thử trên điện thoại
- **Không thêm package.** Avatar dùng `image` + `image_picker` có sẵn; đổi mật khẩu dùng `firebase_auth`.
- **Data/core:** `MoneyTransaction.refundRequestedAt/refundReason/isRefundRequested`, `canRequestRefund(now)` (success + type ∈
  `refundableTypes`, ≤ `refundWindowDays` = 30 ngày, khớp backend); `TransactionRepository.requestRefund(id, {reason})` (bỏ lý do rỗng);
  `PhoneTopupRepository`; `core/carriers.dart` (`carrierPrefixes` có 052, `carrierOf`, `topupAmounts`); `core/app_info.dart`
  (`appVersion` — test so với `pubspec.yaml`); `AuthRepository.changePassword` (reauthenticate bằng mật khẩu cũ + `updatePassword`;
  `requires-recent-login` → `requires_recent_login`); `SessionController.updateProfile`; `compressAvatar` (cắt vuông 256 px JPEG q70,
  `compute`, provider `avatarCompressorProvider`); prefs `notifications.systemEnabled` + `systemNotificationsProvider`; `PasswordField.enabled`.
- **Cài đặt** (thứ tự SPEC): thẻ hồ sơ (avatar `UserAvatar` bấm → Chụp/Thư viện/Xóa ảnh, tên, STK, nút QR → Nhận tiền) → Cài đặt tài khoản
  → Thanh toán và liên kết → Quản lý dữ liệu cá nhân (Sắp ra mắt) → Quản lý tiện ích: Ưu đãi & Thành viên (Sắp ra mắt), Hóa đơn → Cài đặt
  thông báo → Ngôn ngữ (Tiếng Việt, Sắp ra mắt) → Giao diện (skin, cỡ chữ) → Thông tin chung → Đăng xuất. Trang chủ: avatar cạnh lời chào.
- **Route mới** (ngoài shell, không lồng dưới `/settings` để khỏi đụng nhánh tab): `/account`, `/notification-settings`, `/about`, `/phone-topup`.
- **Cài đặt tài khoản** (`SingleChildScrollView` + `Column`): sửa tên (báo "không thay đổi" nếu giống cũ); SĐT, STK, email chỉ đọc; đổi mật
  khẩu (hiện tại, mới ≥ 8 có chữ + số và khác cũ, nhập lại); sai mật khẩu hiện tại → lỗi ngay tại ô "Mật khẩu hiện tại".
- **Cài đặt thông báo:** công tắc "Thông báo hệ thống" (tắt → poller vẫn cập nhật danh sách/badge/số dư, không bắn thông báo; bật lại →
  xin quyền Android 13+) + ghi chú không có FCM. **Thông tin chung:** tên, phiên bản, mô tả, "Giới hạn & hướng dẫn demo" (giả lập ngân
  hàng/nhà mạng/OTP, hạn mức 50 triệu, **số kết thúc 0000 bị nhà mạng giả lập từ chối**, hoàn/hủy không hoàn tiền, không FCM, Gemini gói
  miễn phí, Render ngủ).
- **Chi tiết giao dịch:** nút **Yêu cầu hoàn/hủy** (màu `danger`) chỉ khi `canRequestRefund(clockProvider())` → sheet (`_RefundSheet` tự giữ
  controller — tránh lỗi dispose khi sheet đang đóng) giải thích giả lập + lý do ≤ 200 → API → hiện ngay bản cập nhật, invalidate giao dịch,
  lịch sử, thông báo, SnackBar. Đã yêu cầu → thêm dòng "Thời điểm yêu cầu", "Lý do hoàn/hủy"; nút ẩn.
- **Nạp tiền điện thoại** (Trang chủ khối Chuyển tiền + Tìm kiếm): SĐT mặc định của mình + Dán, dòng nhà mạng theo đầu số (lạ → "Đầu số
  không được hỗ trợ", chặn), `ChoiceChip` mệnh giá (thiếu → "Chọn mệnh giá"), `SourcePicker` Ví + mọi hũ (thiếu tiền → "Số dư không đủ"),
  chỉ ghi "Nhà mạng giả lập", ConfirmSheet → `POST /phone-topups` → `ResultScreen` (thất bại hiện "Nhà mạng từ chối giao dịch").
- **Skin:** không có màu/cỡ chữ/bo góc viết cứng ngoài `lib/app/skins/` (avatar dùng `textTheme`); smoke test các màn Phase 6 + chi tiết
  giao dịch có khối đơn hàng dưới **cả Classic và Midnight**.
- Thêm chức năng vào Tìm kiếm: Nạp tiền điện thoại, Cài đặt tài khoản, Cài đặt thông báo, Thông tin chung.
- 314 test (thêm carriers/052, `canRequestRefund`, phiên bản khớp pubspec, nén avatar, prefs, 2 repository, widget Cài đặt (thứ tự, Sắp ra
  mắt, QR, avatar), Tài khoản (tên, mật khẩu nhập lại sai / sai mật khẩu cũ / thành công), công tắc thông báo, Thông tin chung, hoàn/hủy
  (gửi lý do, hủy sheet, 409, không hiện với nạp tiền, hiện lý do/thời điểm), nạp điện thoại (nhà mạng, đầu số lạ, thiếu tiền, body,
  thất bại), poller khi tắt thông báo, 2 skin). `flutter build apk --debug` chạy được.

## Phase 6b — Quên mật khẩu (làm trước Phase 7; plan Phase 7 chưa duyệt)
Quyết định (22/11/2026): bật `checkRevoked` trong middleware; mã lỗi Quên mật khẩu theo yêu cầu mới (`otp_invalid`, `otp_expired`,
`too_many_attempts`, `rate_limited`, `weak_password`, `reset_failed`), OTP đăng ký giữ mã cũ.

### Backend — xong (22/11/2026)
- Endpoint công khai: `POST /auth/forgot-password/request {phone}`, `POST /auth/forgot-password/reset {phone, otp, newPassword}`;
  Swagger (tag Auth) + Postman (Auth: "Forgot password: request code" lưu `resetCode`, "Forgot password: reset"); 324 test.
- `services/password_reset_service.ts`, doc riêng `phoneVerifications/{phone}_resetPassword` (`purpose: resetPassword`, `sentAt[]`,
  `codeHash`, `salt`, `expiresAt`, `attempts`, `usedAt`) — không đụng doc OTP đăng ký; tái dùng `hashCode`/`codeMatches`/`millis` (export từ
  `otp_service.ts`), `OTP_TTL_SECONDS` (5 phút), `OTP_MAX_ATTEMPTS` (5), `SmsGateway`.
- **Request**: rate limit theo SĐT áp dụng cho **mọi** số (`RESET_RESEND_SECONDS = 60`, `RESET_MAX_PER_HOUR = 5`, đếm `sentAt` trong 1 giờ)
  → `429 rate_limited` + `Retry-After`; chỉ sinh/gửi mã khi `accounts/{phone}` tồn tại; luôn `200 {message, expiresInSeconds, resendAfterSeconds}`
  (+ `demoCode` chỉ khi đã gửi bằng `MockSmsGateway` — giới hạn demo, ghi ở SPEC Làm rõ 1).
- **Reset**: `newPassword` theo quy tắc đăng ký (`isStrongPassword` ở `schemas.ts`: ≥ 8, có chữ + số) → `422 weak_password`; một transaction
  (lỗi trả về chứ không throw để giữ bộ đếm): không có mã / đã dùng / SĐT lạ → `400 otp_invalid`; `attempts ≥ 5` → `429 too_many_attempts`;
  hết hạn → `400 otp_expired`; sai → +1 (lần 5 → 429); đúng → xóa hash, `usedAt` (dùng 1 lần). Sau đó `PasswordAdmin.setPassword` +
  `revokeSessions` (interface `services/password_admin.ts`, mặc định Firebase Admin, tiêm `createApp({ passwordAdmin })`); lỗi → `503 reset_failed`
  "Chưa đặt lại được mật khẩu, vui lòng xin mã mới." + log chỉ mã lỗi (mã OTP đã bị dùng); thành công → notification "Mật khẩu đã được đặt lại".
- **Middleware**: `verifyIdToken(token, true)`; `auth/id-token-revoked` → `401 token_revoked` (thu hồi tính theo giây — test chờ 1,1 s).
  305 test cũ vẫn xanh; thêm 1 lần tra Firebase Auth mỗi request.
- App (lượt sau) cần: `ApiClient` thử lại đúng 1 lần với `getIdToken(true)` khi `token_expired` **hoặc** `token_revoked`; dịch `token_revoked`,
  `too_many_attempts`, `rate_limited`, `weak_password`, `reset_failed`.

### App (Flutter) — xong (22/11/2026), đã thử trên điện thoại
- **`ApiClient`**: `401 token_expired` **hoặc** `token_revoked` → ép làm mới (`getIdToken(true)`) và thử lại **đúng 1 lần** (vẫn 401 thì
  báo lỗi, không thử tiếp); làm mới bị từ chối (phiên đã bị thu hồi do đặt lại mật khẩu ở máy khác) → `ApiException('token_revoked')`
  ("Mật khẩu đã được thay đổi. Vui lòng đăng nhập lại."), Firebase tự đăng xuất → `authStateChanges` → về Đăng nhập. Có test: đổi mật khẩu
  ở Cài đặt (`updatePassword`) rồi gọi API tiếp → 401 `token_revoked` → token mới → thành công, **không bị đăng xuất**.
- `OtpRepository.requestPasswordReset(phone)` (tái dùng `OtpChallenge`, `demoCode` tùy chọn) và `resetPassword({phone, otp, newPassword})`.
- **Đăng nhập**: link "Quên mật khẩu?" → `/forgot-password` (route công khai trong `redirectFor`; `extra` = SĐT đang gõ).
- **`ForgotPasswordScreen`** (trong `AuthScaffold` = `SingleChildScrollView` + `Column`): bước 1 SĐT → "Gửi mã xác minh" → có `demoCode` thì
  hộp thoại "Mã OTP giả lập (demo)" (`OtpDemoDialog`), không có thì SnackBar câu chung "Nếu số điện thoại đã đăng ký…"; bước 2 mã 6 số +
  mật khẩu mới (`Validators.password`) + nhập lại → "Đặt lại mật khẩu" → `go(login)` + SnackBar "Đã đặt lại mật khẩu…". "Gửi lại mã" đếm
  ngược theo `resendAfter` (60 s) hoặc `Retry-After` của `429 rate_limited` (thông báo kèm số giây); "Đổi số điện thoại". Loading + khóa nút
  khi đang gọi; spinner tắt trước khi mở hộp thoại mã (bắt được nhờ test).
- Lỗi tiếng Việt mới: `too_many_attempts`, `rate_limited`, `reset_failed`, `token_revoked`; `weak_password` (dùng chung với lỗi Firebase lúc
  đăng ký) đổi thành câu nêu rõ quy tắc "ít nhất 8 ký tự, gồm cả chữ và số".
- 335 test (thêm `ApiClient` retry `token_revoked` / không retry lần 2 / làm mới bị từ chối, 2 repository + bản dịch, `redirectFor`, widget:
  link từ Đăng nhập, luồng chính, không có mã demo, form chặn nhập lại sai / mật khẩu yếu / mã sai định dạng, 5 lỗi server, `rate_limited`
  đếm ngược, gửi lại sau 60 s, 2 skin, đổi mật khẩu trong Cài đặt rồi gọi API tiếp). `flutter build apk --debug` chạy được.

## Phase 7 — Đóng gói để nộp (4 commit, dừng sau mỗi commit chờ người dùng)
### Commit 1 — release build (22/11/2026)
- **Ký release** (`android/app/build.gradle.kts`): đọc `android/key.properties` (mẫu: `android/key.properties.example`) → `signingConfigs.release`;
  không có file → ký bằng **debug key** + cảnh báo Gradle "android/key.properties not found…" (CI/người khác vẫn build được; **APK nộp phải có
  keystore**). `key.properties`, `*.jks`, `*.keystore` đã nằm trong `.gitignore` (gốc + `android/.gitignore`).
- `applicationId`/`namespace` giữ `com.smartjars.smart_jars` (đã đăng ký trên Firebase; đổi phải đăng ký app Android mới + tải lại
  `google-services.json`). Tên hiển thị "Smart Jars".
- **Icon launcher tự vẽ** (không package mới): `tool/generate_launcher_icon.dart` (package `image`) — hũ thủy tinh + đồng xu vàng trên nền
  xanh Classic `#2E7D32`; sinh `mipmap-*/ic_launcher.png` (legacy, bo góc), `mipmap-*/ic_launcher_foreground.png` + `mipmap-anydpi-v26/ic_launcher.xml`
  (adaptive: background màu `values/ic_launcher_background.xml`, foreground, monochrome). Chạy lại: `dart run tool/generate_launcher_icon.dart`.
- **R8**: release lỗi "Missing class" của ML Kit (bộ nhận dạng Trung/Devanagari/Nhật/Hàn mà app không dùng) → `android/app/proguard-rules.pro`
  chỉ 4 dòng `-dontwarn com.google.mlkit.vision.text.{chinese,devanagari,japanese,korean}.**` (+ `proguardFiles` trong build type release).
  Không cần keep rule cho Firebase / mobile_scanner (thư viện tự kèm consumer rules) — **cần thử trên máy thật** (OCR ML Kit, quét QR, đăng nhập).
- **Quyền cuối cùng (merged manifest release)**: runtime CAMERA, POST_NOTIFICATIONS (đều dùng); cài đặt INTERNET, VIBRATE (thông báo),
  ACCESS_NETWORK_STATE + `com.google.android.providers.gsf.permission.READ_GSERVICES` (Firebase/Play services), WRITE_EXTERNAL_STORAGE
  (`maxSdkVersion=28`, gal), `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` (nội bộ androidx, signature). Không có quyền thừa (không
  `RECEIVE_BOOT_COMPLETED`, không exact alarm) → không cần `tools:node="remove"`.
- **Dung lượng** (`--dart-define=API_BASE_URL=https://smart-jars-api-onrender-com.onrender.com/api/v1`): fat `app-release.apk` **106,7 MB**;
  `--split-per-abi`: armeabi-v7a **33,0 MB**, arm64-v8a **40,2 MB**, x86_64 **43,0 MB**. Nặng chủ yếu do ML Kit OCR (`libmlkit_google_ocr_pipeline.so`
  ~11 MB/ABI + model). **Nộp:** `app-arm64-v8a-release.apk` (máy Android thật từ ~2017 trở đi) + kèm fat APK nếu cần cài lên máy 32-bit/emulator x86_64.
- Kiểm tra `libapp.so` (arm64): không có `10.0.2.2`, không có `http://`; có base URL HTTPS; 1 chuỗi `localhost` là hằng số của thư viện Dart
  (code app trong `lib/` không có). Splash đã có "Đang đánh thức máy chủ…" từ Phase 1 (gọi `/health`, gợi ý 30–60 giây) — không đổi.
- **Kotlin**: `org.jetbrains.kotlin.android` 2.4.0 → **2.4.20** (`android/settings.gradle.kts`); build release thành công, hết cảnh báo
  "Flutter support for your project's Kotlin version (2.4.10) will soon be dropped".
- **Người dùng làm tay**: tạo keystore + `android/key.properties`, build lại release (đã ký thật), cài lên máy thật thử.

## Ghi chú / việc treo
- (Phase 7 commit 1 đã xử lý: nâng Kotlin 2.4.20; ký release bằng keystore riêng qua `android/key.properties`.)
