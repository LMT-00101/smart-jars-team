# Smart Jars — Đặc tả màn hình (chuyển từ `[Mobile] Smart Jars - Spec.xlsx`)

Nguồn gốc: sheet "Giao diện" của file spec. Bảng giữ nguyên nội dung gốc; phần **Làm rõ khi triển khai** ở cuối là quyết định của dự án cho những chỗ spec thiếu hoặc mâu thuẫn — khi hai bên khác nhau, theo phần Làm rõ.

## Trang chủ

| Element | Loại | Hành động / mô tả | Target | Điều kiện | Ghi chú |
| --- | --- | --- | --- | --- | --- |
| Thanh tìm kiếm (mọi chức năng và nội dung đều có thể tìm kiếm được) | Icon | Cho một loạt gợi ý ngân hàng của Việt Nam. Nếu nhập từ khóa cho ra gợi ý hoặc click chọn từ trong gợi ý, màn hình sẽ lập tức chuyển tiếp thành giao diện Chuyển khoản vào ngân hàng đó. |  |  |  |
| Thông báo hệ thống | Icon | Có button "Đọc tất cả" để chuyển toàn bộ thông báo chưa đọc thành đã đọc. |  |  |  |
| Nạp/Rút tiền | Button |  | Nạp/Rút tiền |  | Thao tác chuyển tiền trong ứng dụng |
| Nhận tiền | Button |  | Nhận tiền |  |  |
| Quản lý hũ | Button |  |  |  |  |
| Chuyển hũ | Button |  |  |  |  |
| Ghi nhận chi tiêu | Button |  |  |  |  |
| Số tiền trong ứng dụng | Hiển thị | Có icon con mắt cho phép ẩn/hiện số tiền |  |  |  |
| Chuyển tiền |  |  |  |  | Thao tác thực hiện với các ngân hàng liên kết |
| Chuyền tiền ngân hàng |  |  |  |  |  |
| Thanh toán hóa đơn |  |  |  |  |  |
| Nạp tiền điện thoại |  |  |  |  |  |
| Quỹ nhóm |  |  |  |  |  |

## Bottom navigation bar

| Element | Loại | Hành động / mô tả | Target | Điều kiện | Ghi chú |
| --- | --- | --- | --- | --- | --- |
| Trang chủ |  |  |  |  |  |
| Quản lý hũ |  |  |  |  |  |
| Quét mã QR |  |  |  |  |  |
| Lịch sử giao dịch |  |  | Lịch sử giao dịch |  |  |
| Cài đặt cá nhân |  |  |  |  |  |

## Lịch sử giao dịch

| Element | Loại | Hành động / mô tả | Target | Điều kiện | Ghi chú |
| --- | --- | --- | --- | --- | --- |
| Tổng quan tháng 11 (tháng hiện tại) | Hiển thị |  |  |  |  |
| Tổng chi |  | Hiện tổng số tiền đã chi tiêu trong tháng này |  |  |  |
| So với cùng kỳ (tháng trước) |  |  |  |  |  |
| Giao dịch gần đây | Hiển thị | Ngay bên dưới là danh sách tất cả giao dịch. |  |  |  |
| (Danh sách giao dịch) | Hiển thị + Target | Bấm vào mỗi dòng trong danh sách giao diện, sẽ trỏ đến màn hình Chi tiết giao dịch của mỗi dòng đó |  |  |  |

## Chi tiết giao dịch

| Element | Loại | Hành động / mô tả | Target | Điều kiện | Ghi chú |
| --- | --- | --- | --- | --- | --- |
| Tên giao dịch (VD: Thanh toán Google, Nạp tiền vào hũ từ Vietcombank, Nạp Data Viettel, Thanh toán Grab,...) | Hiển thị |  |  |  |  |
| Trạng thái | Tag | Thành công/ Thất bại |  |  |  |
| Thời gian |  |  |  |  |  |
| Mã giao dịch |  |  |  |  |  |
| Tài khoản/Thẻ |  |  |  |  |  |
| Tổng |  |  |  |  |  |
| Giá gốc |  |  |  | Nếu nạp/chuyển tiền qua lại từ ngân hàng vào hũ, không cần bộ form này. Nếu mua hàng cụ thể, mới hiện ra form này. |  |
| Giá giảm |  |  |  |  |  |
| Danh mục |  |  |  |  |  |
| Thông tin đơn hàng | Hiển thị |  |  |  |  |
| Dịch vụ |  |  |  |  |  |
| Mã đơn hàng |  |  |  |  |  |
| Mô tả |  |  |  |  |  |
| Yêu cầu hoàn/hủy | Button |  |  |  |  |

## Cài đặt cá nhân

| Element | Loại | Hành động / mô tả | Target | Điều kiện | Ghi chú |
| --- | --- | --- | --- | --- | --- |
| Avatar | Hiển thị | Bấm vào avatar, có thể chọn từ bộ sưu tập hoặc chụp hình |  |  |  |
| Tên tài khoản | Hiển thị |  |  |  |  |
| Số tài khoản | Hiển thị |  |  |  |  |
| QR | Button |  | Nhận tiền |  |  |
| Cài đặt tài khoản | Button |  |  |  |  |
| Thanh toàn và liên kết | Button |  |  |  |  |
| Quản lý dữ liệu cá nhân | Button |  |  |  |  |
| Quản lý tiện ích | Ưu đãi & Thành viên |  |  |  |  |
|  | Hóa đơn |  |  |  |  |
| Cài đặt thông báo |  |  | Cài đặt thông báo |  |  |
| Ngôn ngữ |  |  |  |  |  |
| Cỡ chữ |  |  |  |  |  |
| Thông tin chung (về ứng dụng) |  |  |  |  |  |

## Nạp/Rút tiền

| Element | Loại | Hành động / mô tả | Target | Điều kiện | Ghi chú |
| --- | --- | --- | --- | --- | --- |
| Nạp tiền | Tab 1/2 |  |  |  |  |
| Nạp tiền vào | Text hiển thị |  |  |  |  |
| Ứng dụng | Choice | Hiện số tiền đang có trong ứng dụng (chưa chia hũ) |  |  |  |
| Hũ | Choice | Dropdown select một trong các hũ |  |  |  |
| Số tiền cần nạp | Text hiển thị |  |  |  |  |
| Ô nhập số tiền |  | Khi click vào ô, người dùng có thể nhập từ bàn phím số. Khi chưa nhâp gì (mới có con trỏ nháy nháy), hiện ra gợi ý "50.000", "100.000", "200.000". Khi nhập một số bất kỳ, ví dụ "2", các gợi ý tự động "20.000", "200.000", "2.000.000". Nếu nhập "20', các gợi ý tự động "20.000", "200.000", "2.000.000". Nếu nhập "200', các gợi ý tự động "200.000", "2.000.000", "20.000.000". |  |  |  |
| Chọn cách nạp tiền | Text hiển thị |  |  |  |  |
| Nạp từ ngân hàng liên kết | Choice | Dropdown chọn tài khoản cụ thể từ các tài khoản ngân hàng đã liên kết. "Xác nhận" là coi như xong. |  |  | Nạp ngay từ thẻ/tài khoản liên kết |
| Rút tiền | Tab 2/2 |  |  |  | Chuyển vào ứng dụng từ ngân hàng bất kỳ |
| Rút tiền từ | Text hiển thị |  |  |  |  |
| Ứng dụng | Choice | Khi chọn rút tiền từ ứng dụng, là tiền sẽ chuyển từ ứng dụng về lại toàn khoản ngân hàng |  |  |  |
| Hũ tiết kiệm | Choice | Khi chọn rút tiền từ hũ tiết kiệm, tiếp tục dropdown các hũ tiết kiệm đang có, select một hũ để rút tiền về tài khoản ngân hàng |  |  |  |
| Số tiền cần rút | Text hiển thị |  |  |  |  |
| Ô nhập số tiền |  | Khi click vào ô, người dùng có thể nhập từ bàn phím số. Khi chưa nhâp gì (mới có con trỏ nháy nháy), hiện ra gợi ý "50.000", "100.000", "200.000". Khi nhập một số bất kỳ, ví dụ "2", các gợi ý tự động "20.000", "200.000", "2.000.000". Nếu nhập "20', các gợi ý tự động "20.000", "200.000", "2.000.000". Nếu nhập "200', các gợi ý tự động "200.000", "2.000.000", "20.000.000". |  |  |  |
| Rút về tài khoản/thẻ | Text hiển thị | Dropdown ngân hàng/thẻ đã liên kết để người dùng select. Sau khi bấm "Xác nhận" là tiền từ ứng dụng/hũ sẽ được chuyển về tài khoản ngân hàng/thẻ của người dùng. |  |  |  |

## Nhận tiền

| Element | Loại | Hành động / mô tả | Target | Điều kiện | Ghi chú |
| --- | --- | --- | --- | --- | --- |
| Mã QR cá nhân |  |  |  |  |  |
| Tải xuống | Button: Icon + Text | Lưu ảnh QR vào thiết bị |  |  |  |
| Chia sẻ | Button: Icon + Text | Lựa chọn gửi link QR cho tất cả ứng dụng cho phép chia sẻ thông tin |  |  |  |
| Lịch sử nhận tiền |  |  |  |  |  |

## Quản lý hũ

| Element | Loại | Hành động / mô tả | Target | Điều kiện | Ghi chú |
| --- | --- | --- | --- | --- | --- |
| Thêm hũ mới | Button | Không giới hạn số lượng hũ. Đối với tài khoản mới, có sẵn 6 hũ ví dụ: Khẩn cấp, Du lịch, Mua sắm, Học tập, Đầu tư. |  |  |  |
| Danh sách hũ | Hiển thị |  |  |  |  |
| Chuyển hũ | Button |  |  |  |  |
| Biểu đồ phân bổ tỷ lệ các hũ | Pie chart |  |  |  |  |

## Chuyển hũ

| Element | Loại | Hành động / mô tả | Target | Điều kiện | Ghi chú |
| --- | --- | --- | --- | --- | --- |
| Từ hũ nguồn | Select |  |  |  |  |
| Đến hũ đích | Select |  |  |  |  |
| Số tiền chuyển |  | Khi click vào ô, người dùng có thể nhập từ bàn phím số. Khi chưa nhâp gì (mới có con trỏ nháy nháy), hiện ra gợi ý "50.000", "100.000", "200.000". Khi nhập một số bất kỳ, ví dụ "2", các gợi ý tự động "20.000", "200.000", "2.000.000". Nếu nhập "20', các gợi ý tự động "20.000", "200.000", "2.000.000". Nếu nhập "200', các gợi ý tự động "200.000", "2.000.000", "20.000.000". |  |  |  |
| Ghi chú |  |  |  |  |  |
| Xác nhận chuyển hũ | Button |  |  |  |  |

## Chuyển tiền

| Element | Loại | Hành động / mô tả | Target | Điều kiện | Ghi chú |
| --- | --- | --- | --- | --- | --- |
| Nhập số điện thoại/số tài khoản | Ô nhập | Có icon "Dán" (paste nhanh từ Clipboard) |  |  |  |
| Chuyển tiền đến | Hiển thị |  |  |  |  |
| Hũ tiết kiệm khác | Select | Nếu chọn Chuyển đến hũ tiết kiệm khác, có nghĩa là sẽ chuyền tiền cho người khác cũng dùng ứng dụng Hũ tiết kiệm thông minh. Chỉ cần nhập số tài khoản/số điện thoại của người đó là có thể thực hiện chuyển tiền sang bình thường. |  |  |  |
| Ngân hàng | Select |  |  |  |  |
| Từ nguồn | Hiển thị |  |  |  |  |
| Hũ tiết kiệm của tôi | Select | Dropdown các hũ tiết kiệm hiện có cùng số tiền đang có ở mỗi hũ |  |  |  |
| Tài khoản ngân hàng của tôi | Select | Dropdown các hũ tiết kiệm hiện có, không hiện số tiền đang có ở mỗi tài khoản. |  |  |  |

## Lưu ý chung (sheet "Lưu ý")

- Tái sử dụng component.
- Yêu cầu skin dựa trên khung component, không làm lại toàn bộ components.
- Vẽ layout cho từng skin một.
## Làm rõ khi triển khai (quyết định của dự án)

1. **Đăng nhập / Đăng ký** (spec chưa có), kiểu app tài chính:
   - **Số điện thoại là định danh** (10 số, bắt đầu bằng 0) và cũng là số tài khoản. Bên dưới, Firebase Auth dùng email nội bộ `<SĐT>@smartjars.example.com`; người dùng không thấy email này.
   - **Đăng ký:** họ tên, số điện thoại, email (email thật, chỉ là thông tin hồ sơ, không dùng để đăng nhập), mật khẩu ≥ 8 ký tự có chữ và số, nhập lại mật khẩu → **xác minh OTP giả lập**: mã 6 số, hạn 5 phút, sai tối đa 5 lần, gửi lại sau 30 giây. Vì là giả lập nên app hiện mã trong hộp thoại "Mã OTP giả lập (demo)". Xác minh xong mới tạo tài khoản; số đã đăng ký thì báo ngay khi xin mã.
   - **Đăng nhập:** số điện thoại + mật khẩu. Sai số hoặc sai mật khẩu đều hiện cùng một thông báo chung, không tiết lộ số có tồn tại hay không.
   - Splash tự đăng nhập nếu còn phiên.
   - **Quên mật khẩu** (Phase 6b): link "Quên mật khẩu?" ở Đăng nhập → nhập SĐT → mã OTP 6 số qua SMS giả lập (hiện trong hộp thoại "Mã OTP giả lập (demo)") → nhập mã + mật khẩu mới (cùng quy tắc đăng ký: ≥ 8 ký tự, có chữ và số) + nhập lại → về Đăng nhập. Mã hết hạn sau 5 phút, dùng một lần, khóa sau 5 lần nhập sai (phải xin mã mới); mỗi SĐT xin mã tối đa 1 lần/60 giây và 5 lần/giờ. **Không lộ SĐT có đăng ký hay không**: luôn trả cùng thông báo "Nếu số điện thoại đã đăng ký, mã xác minh đã được gửi." và cùng giới hạn; chỉ số đã đăng ký mới thật sự nhận mã. *Giới hạn của chế độ demo:* SMS giả lập trả kèm mã (`demoCode`) nên với số chưa đăng ký sẽ không có hộp thoại mã — với nhà cung cấp SMS thật, hai trường hợp giống hệt nhau. Đặt lại thành công → **mọi phiên đăng nhập khác bị đăng xuất** (token cũ bị thu hồi) và có thông báo "Mật khẩu đã được đặt lại".
2. **6 hũ mặc định**: spec liệt kê 5; thêm "Thiết yếu" thành 6: Thiết yếu, Khẩn cấp, Du lịch, Mua sắm, Học tập, Đầu tư. Hũ có cờ `isSavings`; mặc định Khẩn cấp, Du lịch, Đầu tư là hũ tiết kiệm.
3. **Ví (tiền "Ứng dụng")** là số dư chưa chia vào hũ (`walletBalance`).
4. **Chuyển tiền → "Tài khoản ngân hàng của tôi"**: spec ghi "Dropdown các hũ tiết kiệm" là chép nhầm; đúng là dropdown thẻ/tài khoản đã liên kết, không hiện số dư.
5. **Rút tiền**: bỏ qua ghi chú "Chuyển vào ứng dụng từ ngân hàng bất kỳ" (ngược chiều). Rút = từ Ví hoặc hũ tiết kiệm → thẻ liên kết. Chỉ Ví hoặc hũ tiết kiệm (`isSavings`): backend chặn rút từ hũ thường (`400 jar_not_savings`), tab Rút chỉ liệt kê hũ tiết kiệm.
6. **Ngân hàng là giả lập** (`MockBankGateway`): trễ 1–2 giây, từ chối khi > 50.000.000 đ/giao dịch → giao dịch "Thất bại".
7. **Ghi nhận chi tiêu** (spec chỉ có nút): form gồm hũ, số tiền, danh mục (Ăn uống, Di chuyển, Mua sắm, Hóa đơn, Giải trí, Sức khỏe, Giáo dục, Khác), ngày (DatePicker), ghi chú, nút "Quét hóa đơn".
8. **Quản lý hóa đơn (tính năng thêm)**: chụp/chọn ảnh → OCR (Gemini **gọi từ backend** `POST /receipts/scan` — không dùng Firebase AI Logic; dự phòng ML Kit offline khi backend báo 503/504 hoặc mất mạng) → màn xem lại sửa được cửa hàng, ngày, tổng, danh sách món, danh mục, hũ → Lưu = chi tiêu + hóa đơn (`POST /receipts`). Danh sách hóa đơn theo tháng, lọc danh mục, tổng theo danh mục. Lối vào: Ghi nhận chi tiêu và Cài đặt → Quản lý tiện ích → Hóa đơn.
   - **Quét chỉ đọc**, không ghi tiền. Gemini chỉ gợi ý **danh mục**; hũ do người dùng chọn ở màn xem lại.
   - **Giới hạn quét** (bảo vệ hạn mức miễn phí): mỗi người tối đa 1 lần / 5 giây và 30 lần / ngày (giờ Việt Nam); vượt → báo "thử lại sau".
   - **Quyền riêng tư:** dùng Gemini gói miễn phí; theo điều khoản hiện tại Google có thể dùng dữ liệu gửi lên (ảnh hóa đơn) để cải thiện sản phẩm. App hiện dòng nhắc trước khi quét; khi demo nên dùng hóa đơn mẫu. Backend không bao giờ ghi ảnh hay chữ đọc được vào log.
   - **Hóa đơn ngày cũ:** giao dịch chi tiêu được ghi vào **ngày trên hóa đơn** (12:00 giờ Việt Nam ngày đó; hóa đơn hôm nay giữ giờ thật), nhưng **hũ bị trừ ngay lúc lưu**. Vì vậy lưu một hóa đơn của tháng trước sẽ làm **số liệu tháng cũ thay đổi** (Tổng chi tháng đó, % so với tháng trước, tổng hóa đơn theo danh mục), còn số dư hũ hiện tại giảm ngay. Ngày trên hóa đơn không được ở tương lai.
   - Chi tiết giao dịch tạo từ hóa đơn có `order` (Giá gốc = tổng trước giảm giá, Giá giảm, Dịch vụ = danh mục, Mô tả = danh sách món) — xem mục 9.
9. **Chi tiết giao dịch**: khối Giá gốc/Giá giảm/Danh mục/Thông tin đơn hàng chỉ hiện khi transaction có `order` (từ hóa đơn hoặc nạp điện thoại). "Yêu cầu hoàn/hủy" chỉ đổi trạng thái thành `refundRequested`.
   - **Quy tắc hoàn/hủy** (`POST /transactions/{id}/refund-request`, lý do tùy chọn ≤ 200 ký tự): chỉ giao dịch **thành công** chi ra ngoài — ghi nhận chi tiêu / hóa đơn (`expense`), chuyển cho người khác (`p2pOut`), chuyển ra ngân hàng (`bankTransfer`), nạp điện thoại (`phoneTopup`); trong **30 ngày** kể từ lúc giao dịch; mỗi giao dịch **một lần** (lần sau → đã yêu cầu). Không áp dụng cho nạp/rút, chuyển hũ, tiền nhận được, giao dịch thất bại.
   - Là **giả lập**: không hoàn tiền, không đổi số dư, không đụng giao dịch `p2pIn` của người nhận; chỉ ghi trạng thái, thời điểm, lý do và một thông báo "Đã gửi yêu cầu hoàn/hủy".
10. **Lịch sử**: "Tổng quan tháng" = tháng hiện tại; "So với cùng kỳ" = % chênh lệch tổng chi so với tháng trước. **Tổng chi** chỉ tính chi tiêu thật đã thành công: ghi nhận chi tiêu (`expense`), chuyển tiền cho người khác (`p2pOut`), chuyển ra ngân hàng (`bankTransfer`), nạp điện thoại (`phoneTopup`); không tính rút tiền về thẻ của mình (`withdraw`), chuyển hũ và giao dịch thất bại. Giao dịch **đã yêu cầu hoàn/hủy vẫn tính** vào Tổng chi (tiền chưa được hoàn). Tháng tính theo giờ Việt Nam.
11. **Thanh tìm kiếm**: tìm ngân hàng (chọn → form Chuyển tiền ra ngân hàng đó), chức năng (theo tên nút), hũ, giao dịch, hóa đơn (theo tên). Lưu 10 từ khóa gần nhất.
12. **QR**: nội dung `smartjars://pay?acc=<STK>`; tab Quét QR đọc mã này → form Chuyển tiền điền sẵn.
13. **Bị cắt** (nút vẫn hiện, bấm ra "Sắp ra mắt"): Thanh toán hóa đơn điện/nước, Quỹ nhóm, Ưu đãi & Thành viên, Ngôn ngữ, Quản lý dữ liệu cá nhân.
   - **Nạp tiền điện thoại: có làm (Phase 6)** — `POST /phone-topups`: nạp cho số bất kỳ (10 số), mệnh giá 10.000 / 20.000 / 50.000 / 100.000 / 200.000 / 500.000 đ, trả từ Ví hoặc một hũ. Nhà mạng nhận theo đầu số: Viettel 086, 096, 097, 098, 032–039; Vinaphone 088, 091, 094, 081–085; MobiFone 089, 090, 093, 070, 076–079; Vietnamobile 092, 052, 056, 058; Gmobile 099, 059 (đầu số khác → báo không hỗ trợ). Giao dịch `phoneTopup` (danh mục Hóa đơn) có `order` (Dịch vụ "Nạp tiền điện thoại <nhà mạng>", mã đơn `TU…`, mô tả "Nạp 50.000 đ cho <SĐT>").
   - **Nhà mạng là giả lập** (`MockPhoneTopupGateway`): **số kết thúc bằng `0000` bị từ chối** → giao dịch "Thất bại" (lý do: nhà mạng từ chối), **không trừ tiền**, vẫn có thông báo — giống chuyển ngân hàng thất bại. Số khác thành công ngay (không trễ, không hạn mức 50.000.000 đ vì không qua ngân hàng).
14. **Chuyển tiền** (`POST /transfers`):
    - **Nguồn:** Ví, hũ tiết kiệm (`isSavings`; hũ thường → `400 jar_not_savings`) hoặc thẻ liên kết (ngân hàng trừ thẻ, số dư trong app không đổi). Spec gốc chỉ có hũ tiết kiệm và thẻ; thêm Ví cho đồng bộ với Rút tiền.
    - **Đích:** người dùng Smart Jars khác theo số tài khoản = SĐT (tra `accounts/{SĐT}`; không có → `404 account_not_found`; số của chính mình → `400 self_transfer`), tiền vào **Ví** người nhận; hoặc tài khoản ngân hàng (BIN, số TK, tên chủ TK; chỉ lưu 4 số cuối).
    - Một Firestore transaction: trừ nguồn, cộng Ví người nhận, ghi `p2pOut` (người gửi) + `p2pIn` (người nhận) và thông báo cho cả hai. Ra ngân hàng ghi `bankTransfer`.
    - Ví/hũ → người dùng Smart Jars là chuyển nội bộ, không qua ngân hàng nên không có hạn mức 50.000.000 đ. Có dính ngân hàng (nguồn là thẻ hoặc đích là ngân hàng) thì qua `MockBankGateway`: > 50.000.000 đ → giao dịch "Thất bại" chỉ ghi cho người gửi, không đổi số dư, người nhận không nhận gì.
    - **Giới hạn đã biết:** ngân hàng được gọi **trước** khi Firestore transaction đọc lại số dư (không giữ transaction chờ 1–2 giây). Thiếu tiền được kiểm tra cả trước khi gọi ngân hàng và trong transaction; nếu số dư bị tiêu mất trong lúc chờ ngân hàng, API trả `400 insufficient_balance` dù ngân hàng giả lập đã "đồng ý" (với ngân hàng thật sẽ cần bước hoàn/hủy lệnh). Giống Nạp/Rút ở Phase 3.
