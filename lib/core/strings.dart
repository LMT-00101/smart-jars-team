import 'exceptions.dart';

/// All user-visible Vietnamese text.
abstract final class S {
  // App
  static const appName = 'Smart Jars';
  static const appTagline = 'Quản lý tiền thông minh theo hũ';
  static const comingSoon = 'Sắp ra mắt';
  static const retry = 'Thử lại';

  // Splash
  static const splashConnecting = 'Đang kết nối máy chủ…';
  static const splashWaking = 'Đang đánh thức máy chủ…';
  static const splashWakingHint =
      'Máy chủ miễn phí đang ngủ, lần mở đầu có thể mất 30–60 giây.';
  static const splashFailed = 'Không kết nối được máy chủ';

  // Auth
  static const loginTitle = 'Đăng nhập';
  static const loginButton = 'Đăng nhập';
  static const loginNoAccount = 'Chưa có tài khoản?';
  static const loginGoRegister = 'Đăng ký';
  static const forgotPassword = 'Quên mật khẩu?';

  // Forgot password
  static const forgotPasswordTitle = 'Quên mật khẩu';
  static const forgotPasswordIntro =
      'Nhập số điện thoại đã đăng ký. Chúng tôi sẽ gửi mã xác minh để bạn đặt '
      'mật khẩu mới.';
  static const sendResetCode = 'Gửi mã xác minh';
  static const resetCodeSentGeneric =
      'Nếu số điện thoại đã đăng ký, mã xác minh đã được gửi.';
  static String resetCodeFor(String phone) => 'Mã xác minh gửi tới số $phone';
  static const changePhone = 'Đổi số điện thoại';
  static const resetPasswordButton = 'Đặt lại mật khẩu';
  static const passwordResetDone =
      'Đã đặt lại mật khẩu. Hãy đăng nhập bằng mật khẩu mới.';
  static const registerTitle = 'Đăng ký';
  static const registerButton = 'Tiếp tục';
  static const registerHaveAccount = 'Đã có tài khoản?';
  static const registerGoLogin = 'Đăng nhập';
  static const registerPhoneHint =
      'Dùng để đăng nhập và cũng là số tài khoản của bạn';
  static const registerEmailHint = 'Thông tin liên hệ, không dùng để đăng nhập';
  static const fieldDisplayName = 'Họ và tên';
  static const fieldEmail = 'Email';
  static const fieldPhone = 'Số điện thoại';
  static const fieldPassword = 'Mật khẩu';
  static const fieldConfirmPassword = 'Nhập lại mật khẩu';
  static const showPassword = 'Hiện mật khẩu';
  static const hidePassword = 'Ẩn mật khẩu';

  // OTP
  static const otpTitle = 'Xác minh số điện thoại';
  static String otpInstruction(String phone) =>
      'Nhập mã gồm 6 chữ số đã gửi tới số $phone';
  static const otpField = 'Mã OTP';
  static const otpVerifyButton = 'Xác minh và tạo tài khoản';
  static const otpResend = 'Gửi lại mã';
  static String otpResendIn(int seconds) => 'Gửi lại mã sau $seconds giây';
  static const otpCodeInvalidFormat = 'Mã OTP gồm 6 chữ số';
  static const otpDemoTitle = 'Mã OTP giả lập (demo)';
  static const otpDemoBody =
      'Ứng dụng demo không gửi SMS thật. Mã xác minh của bạn là:';
  static const otpDemoOk = 'Đã hiểu';
  static const otpSent = 'Đã gửi mã OTP tới số điện thoại của bạn.';
  static const otpSessionMissing =
      'Phiên đăng ký đã hết. Vui lòng nhập lại thông tin.';
  static const otpBackToRegister = 'Quay lại đăng ký';

  // Validation
  static const displayNameRequired = 'Vui lòng nhập họ tên';
  static const displayNameTooLong = 'Họ tên tối đa 50 ký tự';
  static const emailRequired = 'Vui lòng nhập email';
  static const emailInvalid = 'Email không hợp lệ';
  static const phoneRequired = 'Vui lòng nhập số điện thoại';
  static const phoneInvalid = 'Số điện thoại gồm 10 số, bắt đầu bằng 0';
  static const passwordRequired = 'Vui lòng nhập mật khẩu';
  static const passwordTooShort = 'Mật khẩu tối thiểu 8 ký tự';
  static const passwordNeedsLetterAndDigit = 'Mật khẩu phải có cả chữ và số';
  static const confirmPasswordMismatch = 'Mật khẩu nhập lại không khớp';

  // Navigation
  static const tabHome = 'Trang chủ';
  static const tabJars = 'Quản lý hũ';
  static const tabScan = 'Quét QR';
  static const tabHistory = 'Lịch sử';
  static const tabSettings = 'Cài đặt';

  // Home
  static String greeting(String name) => 'Xin chào, $name';
  static const accountNo = 'Số tài khoản';
  static const walletBalance = 'Số dư ví';
  static const hiddenAmount = '•••••• đ';
  static const showBalance = 'Hiện số dư';
  static const hideBalance = 'Ẩn số dư';
  static const actionTopUpWithdraw = 'Nạp/Rút tiền';
  static const actionReceive = 'Nhận tiền';
  static const actionManageJars = 'Quản lý hũ';
  static const actionJarTransfer = 'Chuyển hũ';
  static const actionRecordExpense = 'Ghi nhận chi tiêu';
  static const transferSection = 'Chuyển tiền';
  static const actionBankTransfer = 'Chuyển tiền ngân hàng';
  static const actionPayBills = 'Thanh toán hóa đơn';
  static const actionPhoneTopUp = 'Nạp tiền điện thoại';
  static const actionGroupFund = 'Quỹ nhóm';

  // Jars
  static const wallet = 'Ví';
  static const jarsTotal = 'Tổng tiền trong các hũ';
  static const jarsChartTitle = 'Phân bổ các hũ';
  static const jarsChartEmpty =
      'Các hũ chưa có tiền. Chuyển tiền từ Ví vào hũ để bắt đầu.';
  static const jarsEmpty = 'Bạn chưa có hũ nào.';
  static const savingsTag = 'Tiết kiệm';
  static const addJar = 'Thêm hũ';
  static const editJar = 'Sửa hũ';
  static const jarName = 'Tên hũ';
  static const jarIcon = 'Biểu tượng';
  static const jarColor = 'Màu';
  static const jarIsSavings = 'Hũ tiết kiệm';
  static const jarIsSavingsHint = 'Có thể rút về ngân hàng liên kết';
  static const save = 'Lưu';
  static const cancel = 'Hủy';
  static const delete = 'Xóa';
  static const deleteJar = 'Xóa hũ';
  static String deleteJarConfirm(String name) =>
      'Xóa hũ "$name"? Chỉ xóa được hũ không còn tiền.';
  // Jar sheet (Phase 8c)
  static const jarTabTransfer = 'Chuyển tiền';
  static const moveIn = 'Nạp vào hũ';
  static const moveOut = 'Rút ra';
  static const moveFromLabel = 'Nguồn tiền';
  static const moveToLabel = 'Nhận tiền vào';
  static const allAmount = 'Tất cả';
  static const moveButton = 'Chuyển';
  static String movedDone(String money) => 'Đã chuyển $money.';
  static const moreOptions = 'Tùy chọn khác';
  static const sweepTitle = 'Gom tiền về Ví';
  static const sweepHint = 'Chọn các hũ để chuyển toàn bộ số dư về Ví.';
  static String sweepToWallet(String money) => 'Về Ví $money';
  static String sweepButton(int count) => 'Gom $count hũ về Ví';
  static String sweepConfirm(int count, String money) =>
      'Chuyển $money từ $count hũ về Ví?';
  static String sweepDone(String money, int count) =>
      'Đã gom $money từ $count hũ về Ví.';
  static const jarSaved = 'Đã lưu hũ.';
  static const jarDeleted = 'Đã xóa hũ.';
  static const jarNameRequired = 'Vui lòng nhập tên hũ';
  static const jarNameTooLong = 'Tên hũ tối đa 30 ký tự';
  static const loadFailed = 'Không tải được dữ liệu.';

  // Statistics (Phase 8b)
  static const statsTitle = 'Thống kê';
  static const statsIncome = 'Thu';
  static const statsExpense = 'Chi';
  static const statsMonthlyTitle = 'Thu chi theo tháng';
  static const statsByJarTitle = 'Chi theo hũ';
  static const statsEmptyMonth = 'Chưa có khoản chi nào trong tháng này';
  static String shortMonth(int month) => 'T$month';
  static String homeMonth(int month) => 'Tháng $month';
  static const statsLinkedCards = 'Thẻ liên kết';
  static String spentOfIncome(int percent) => 'Đã chi $percent% thu nhập';
  static String topSpender(String label) => 'Chi nhiều nhất: $label';

  // Monthly plan (Kế hoạch tháng)
  static const planTitle = 'Kế hoạch tháng';
  static const planEditTitle = 'Sửa kế hoạch';
  static String planMonth(int month, int year) => 'Tháng $month/$year';
  static const planIntroTitle = 'Chia tiền theo 6 hũ';
  static const planIntroBody =
      'Mỗi tháng, chia thu nhập vào các hũ theo tỷ lệ: 55% chi tiêu thiết yếu '
      'và 45% cho các mục tiêu còn lại. Bạn có thể chỉnh tỷ lệ theo ý mình.';
  static const planCreate = 'Lập kế hoạch';
  static const planExpectedIncome = 'Thu nhập dự kiến';
  static const planSpendingSection = 'Hũ chi tiêu';
  static const planSavingsSection = 'Hũ tiết kiệm';
  static const planSpentOfPlanned = 'Đã chi / dự kiến chi';
  static const planRemainingToSpend = 'Còn được chi';
  static String planRemaining(String amount) => 'Còn được chi $amount';
  static String planOver(String amount) => 'Vượt $amount';
  static const planOverLabel = 'Vượt kế hoạch chi';
  static const planStatusWarning = 'Sắp hết kế hoạch chi';
  static const planStatusExceeded = 'Đã vượt kế hoạch chi';
  static String planUsedOf(String used, String planned, String percent) =>
      'Đã chi $used / $planned ($percent)';
  static String planSavedOf(String saved, String planned) =>
      'Đã để dành $saved / $planned tháng này';
  static String planUnassigned(int percent) => 'Còn $percent% chưa chia';
  static const planUnassignedHint =
      'Tổng tỷ lệ chưa đủ 100%. Hãy sửa kế hoạch để chia tiền vào hũ.';
  static const planEditButton = 'Sửa kế hoạch';
  static const planDistributeButton = 'Chia tiền vào hũ';
  static const planNoTrackedJars = 'Chưa có hũ nào được chia tỷ lệ.';
  static const planIncomeLabel = 'Thu nhập dự kiến mỗi tháng';
  static const planIncomeRequired = 'Vui lòng nhập thu nhập lớn hơn 0';
  static const planJarsHeader = 'Tỷ lệ cho từng hũ';
  static String planAssigned(int percent) => 'Đã chia $percent%';
  static const planUseDefaults = 'Dùng tỷ lệ 6 hũ';
  static const planSave = 'Lưu kế hoạch';
  static const planSaved = 'Đã lưu kế hoạch.';
  static const planPercentHint = '%';
  static const planDecrease = 'Giảm 1%';
  static const planIncrease = 'Tăng 1%';
  static const planPercentMustBe100 = 'Tổng tỷ lệ phải bằng 100%.';
  static const distributeTitle = 'Chia tiền vào hũ';
  static const distributeWalletBalance = 'Số dư Ví';
  static const distributeAmountLabel = 'Số tiền chia';
  static const distributePreview = 'Mỗi hũ nhận';
  static const distributeConfirm = 'Chia tiền';
  static const distributeOverWallet = 'Số dư Ví không đủ.';
  static const distributeNeedAmount = 'Vui lòng nhập số tiền cần chia';
  static const distributeDone = 'Đã chia tiền vào hũ';
  static const distributeNote = 'Chia thu nhập theo kế hoạch';
  static String distributeTotal(int jars) => 'Tổng chia vào $jars hũ';

  // Amount
  static const amount = 'Số tiền';
  static const amountHint = 'Nhập số tiền';
  static const currencySuffix = 'đ';
  static const amountRequired = 'Vui lòng nhập số tiền';
  static const amountPositive = 'Số tiền phải lớn hơn 0';
  static const amountOverBalance = 'Số dư không đủ';
  static String availableBalance(String money) => 'Số dư khả dụng: $money';

  // Jar transfer
  static const jarTransferTitle = 'Chuyển hũ';
  static const transferFrom = 'Từ hũ nguồn';
  static const transferTo = 'Đến hũ đích';
  static const note = 'Ghi chú';
  static const noteHint = 'Không bắt buộc';
  static const confirmJarTransfer = 'Xác nhận chuyển hũ';
  static const pickSource = 'Chọn nguồn';
  static const pickTarget = 'Chọn đích';
  static const pickJar = 'Chọn hũ';

  // Expense
  static const expenseTitle = 'Ghi nhận chi tiêu';
  static const expenseJar = 'Chi từ hũ';
  static const expenseCategoryLabel = 'Danh mục';
  static const expenseDate = 'Ngày chi';
  static const scanReceipt = 'Quét hóa đơn';
  static const saveExpense = 'Lưu chi tiêu';
  static const noJarWithMoney = 'Hãy tạo hũ trước khi ghi chi tiêu.';

  static String expenseCategory(String code) => switch (code) {
    'food' => 'Ăn uống',
    'transport' => 'Di chuyển',
    'shopping' => 'Mua sắm',
    'bills' => 'Hóa đơn',
    'entertainment' => 'Giải trí',
    'health' => 'Sức khỏe',
    'education' => 'Giáo dục',
    _ => 'Khác',
  };

  // Result
  static const resultSuccess = 'Giao dịch thành công';
  static const resultFailed = 'Giao dịch thất bại';
  static const txCode = 'Mã giao dịch';
  static const txTime = 'Thời gian';
  static const txSource = 'Nguồn';
  static const txTarget = 'Đích';
  static const done = 'Xong';
  static const txReason = 'Lý do';

  static String failureReason(String code) => switch (code) {
    'bank_limit_exceeded' => 'Vượt hạn mức ngân hàng 50.000.000 đ/giao dịch',
    'carrier_rejected' => 'Nhà mạng từ chối giao dịch',
    _ => 'Ngân hàng từ chối giao dịch',
  };

  static String txStatus(String status) => switch (status) {
    'success' => 'Thành công',
    'failed' => 'Thất bại',
    'refundRequested' => 'Đã yêu cầu hoàn/hủy',
    _ => status,
  };

  // Linked banks
  static const linkedBanksTitle = 'Thanh toán và liên kết';
  static const linkedBanksEmpty = 'Bạn chưa liên kết ngân hàng nào.';
  static const linkBank = 'Liên kết ngân hàng';
  static const linkBankTitle = 'Liên kết ngân hàng mới';
  static const searchBank = 'Tìm ngân hàng (tên hoặc mã)';
  static const noBankFound = 'Không tìm thấy ngân hàng phù hợp.';
  static const pickBank = 'Chọn ngân hàng';
  static const changeBank = 'Đổi ngân hàng';
  static const accountNumber = 'Số tài khoản / số thẻ';
  static const accountNumberHint = 'Chỉ lưu 4 số cuối';
  static const accountNumberRequired = 'Vui lòng nhập số tài khoản/thẻ';
  static const accountNumberInvalid = 'Số tài khoản/thẻ gồm 6–19 chữ số';
  static const holderName = 'Tên chủ tài khoản';
  static const holderNameRequired = 'Vui lòng nhập tên chủ tài khoản';
  static const holderNameTooLong = 'Tên chủ tài khoản tối đa 50 ký tự';
  static const bankLinked = 'Đã liên kết ngân hàng.';
  static const bankUnlinked = 'Đã hủy liên kết.';
  static const unlinkBank = 'Hủy liên kết';
  static String unlinkBankConfirm(String label) =>
      'Hủy liên kết $label? Bạn có thể liên kết lại sau.';
  static const bankListFailed = 'Không tải được danh sách ngân hàng.';

  // Top-up / withdraw
  static const topupWithdrawTitle = 'Nạp/Rút tiền';
  static const topupTab = 'Nạp tiền';
  static const withdrawTab = 'Rút tiền';
  static const topupInto = 'Nạp tiền vào';
  static const topupAmount = 'Số tiền cần nạp';
  static const topupFrom = 'Nạp từ ngân hàng liên kết';
  static const withdrawFrom = 'Rút tiền từ';
  static const withdrawAmount = 'Số tiền cần rút';
  static const withdrawTo = 'Rút về tài khoản/thẻ';
  static const destApp = 'Ứng dụng';
  static const destJar = 'Hũ';
  static const destSavingsJar = 'Hũ tiết kiệm';
  static const pickLinkedBank = 'Chọn tài khoản/thẻ';
  static const noSavingsJar =
      'Bạn chưa có hũ tiết kiệm. Bật "Hũ tiết kiệm" khi sửa hũ để rút từ hũ.';
  static const bankLimitHint =
      'Ngân hàng giả lập: hạn mức 50.000.000 đ/giao dịch, xử lý 1–2 giây.';
  static const confirm = 'Xác nhận';
  static const confirmTopupTitle = 'Xác nhận nạp tiền';
  static const confirmWithdrawTitle = 'Xác nhận rút tiền';
  static String confirmTopupMessage(String money, String to, String bank) =>
      'Nạp $money vào $to từ $bank.';
  static String confirmWithdrawMessage(
    String money,
    String from,
    String bank,
  ) => 'Rút $money từ $from về $bank.';
  static String jarPhrase(String name) => 'hũ $name';

  // History
  static String monthOverview(int month) => 'Tổng quan tháng $month';
  static const totalSpent = 'Tổng chi';
  static const comparedToLastMonth = 'So với tháng trước';
  static const noLastMonthData = 'Chưa có chi tiêu tháng trước';
  static const sameAsLastMonth = 'Không đổi';
  static const recentTransactions = 'Giao dịch gần đây';
  static const historyEmpty = 'Tháng này chưa có giao dịch.';

  // Transaction detail
  static const txDetailTitle = 'Chi tiết giao dịch';
  static const txStatusLabel = 'Trạng thái';
  static const txAccount = 'Tài khoản/Thẻ';
  static const txTotal = 'Tổng';

  // Transfer
  static const actionTransfer = 'Chuyển tiền';
  static const transferTitle = 'Chuyển tiền';
  static const transferTarget = 'Chuyển tiền đến';
  static const targetSmartJars = 'Smart Jars';
  static const targetBank = 'Ngân hàng';
  static const recipientAccount = 'Số tài khoản / số điện thoại';
  static const recipientAccountHint =
      'Số tài khoản Smart Jars là số điện thoại';
  static const paste = 'Dán';
  static const pasteNotAccount =
      'Nội dung đã sao chép không phải số tài khoản Smart Jars.';
  static const recipientLookingUp = 'Đang tìm người nhận…';
  static const recipientNotFound = 'Không tìm thấy tài khoản Smart Jars này.';
  static const recipientIsSelf = 'Đây là số tài khoản của bạn.';
  static const recipientRequired = 'Vui lòng nhập số tài khoản người nhận';
  static const recipientNotReady = 'Vui lòng chờ hiện tên người nhận';
  static const recipientName = 'Người nhận';
  static const receiverBank = 'Ngân hàng nhận';
  static const receiverAccountNumber = 'Số tài khoản nhận';
  static const transferSourceLabel = 'Từ nguồn';
  static const sourceWallet = 'Ví';
  static const sourceSavingsJars = 'Hũ tiết kiệm của tôi';
  static const sourceCards = 'Tài khoản ngân hàng của tôi';
  static const cardSourceHint = 'Ngân hàng sẽ trừ tiền trên thẻ này.';
  static const transferAmount = 'Số tiền chuyển';
  static const transferNote = 'Lời nhắn';
  static const confirmTransferTitle = 'Xác nhận chuyển tiền';
  static String confirmTransferMessage(String money, String from, String to) =>
      'Chuyển $money từ $from đến $to.';
  static String confirmTransferNote(String note) => 'Lời nhắn: $note';

  // Receive
  static const receiveTitle = 'Nhận tiền';
  static const receiveHint =
      'Đưa mã này cho người chuyển quét bằng ứng dụng Smart Jars.';
  static const copyAccountNo = 'Sao chép số tài khoản';
  static const copied = 'Đã sao chép.';
  static const download = 'Tải xuống';
  static const share = 'Chia sẻ';
  static const qrSaved = 'Đã lưu mã QR vào Thư viện ảnh.';
  static const qrSaveDenied =
      'Chưa có quyền lưu ảnh. Hãy cấp quyền trong Cài đặt của điện thoại.';
  static const qrSaveFailed = 'Không lưu được ảnh QR.';
  static String shareQrText(String name, String accountNo, String link) =>
      'Chuyển tiền cho $name qua Smart Jars – STK $accountNo: $link';
  static const receiveHistory = 'Lịch sử nhận tiền (tháng này)';
  static const receiveHistoryEmpty = 'Tháng này chưa nhận khoản tiền nào.';

  // Scan
  static const scanHint = 'Đưa mã QR Smart Jars vào khung để quét';
  static const scanNotSmartJars = 'Mã QR này không phải mã Smart Jars.';
  static const scanNoCodeInImage = 'Không tìm thấy mã QR trong ảnh.';
  static const scanPickImage = 'Chọn ảnh';
  static const scanTorch = 'Đèn flash';
  static const cameraDenied =
      'Ứng dụng chưa có quyền dùng camera. Hãy cấp quyền Camera cho Smart Jars '
      'trong Cài đặt của điện thoại rồi thử lại.';
  static const cameraUnavailable = 'Không mở được camera trên thiết bị này.';

  // Notifications
  static const notificationsTitle = 'Thông báo';
  static const notificationsEmpty = 'Chưa có thông báo nào.';
  static const readAll = 'Đọc tất cả';
  static String unreadNotifications(int count) => '$count thông báo chưa đọc';

  // Search
  static const searchHint = 'Tìm ngân hàng, chức năng, hũ, giao dịch';
  static const search = 'Tìm kiếm';
  static const recentSearches = 'Tìm kiếm gần đây';
  static const clearRecentSearches = 'Xóa lịch sử tìm kiếm';
  static const suggestedBanks = 'Chuyển tiền đến ngân hàng';
  static const searchFeatures = 'Chức năng';
  static const searchBanks = 'Ngân hàng';
  static const searchJars = 'Hũ';
  static const searchTransactions = 'Giao dịch';
  static const searchTypeMore = 'Nhập ít nhất 2 ký tự để tìm giao dịch';
  static const searchNoResult = 'Không tìm thấy kết quả phù hợp.';
  static const featureLinkedBanks = 'Liên kết ngân hàng';
  static const searchReceipts = 'Hóa đơn (tháng này)';

  // Receipts
  static const receiptsTitle = 'Hóa đơn';
  static const scanReceiptTitle = 'Quét hóa đơn';
  static const scanPrivacyNote =
      'Ảnh hóa đơn được gửi tới Google Gemini để đọc.';
  static const scanOfflineNote =
      'Khi không kết nối được máy chủ, ứng dụng đọc ngay trên máy (kém chính xác hơn).';
  static const takePhoto = 'Chụp ảnh';
  static const pickFromGallery = 'Chọn từ thư viện';
  static const readingReceipt = 'Đang đọc hóa đơn…';
  static const readingReceiptHint = 'Có thể mất tới 1 phút.';
  static const readingOffline = 'Máy chủ không đọc được, đang đọc trên máy…';
  static const scanAgain = 'Chụp lại';
  static const enterManually = 'Nhập tay';
  static String retryAfterSeconds(int seconds) =>
      'Vui lòng thử lại sau $seconds giây.';
  static const reviewReceiptTitle = 'Xem lại hóa đơn';
  static const reviewOfflineBanner =
      'Hóa đơn được đọc trên máy, hãy kiểm tra kỹ tên cửa hàng, ngày và tổng tiền.';
  static const reviewGeminiBanner =
      'Kiểm tra và sửa lại nếu có chỗ đọc sai trước khi lưu.';
  static const merchant = 'Tên cửa hàng';
  static const merchantRequired = 'Vui lòng nhập tên cửa hàng';
  static const purchaseDate = 'Ngày mua';
  static const receiptJar = 'Trừ tiền từ hũ';
  static const receiptItems = 'Các món';
  static const receiptNoItems = 'Chưa có món nào (không bắt buộc).';
  static const addItem = 'Thêm món';
  static const removeItem = 'Xóa món';
  static const itemName = 'Tên món';
  static const itemNameRequired = 'Nhập tên món';
  static const itemQty = 'SL';
  static const itemAmount = 'Thành tiền';
  static const useItemsTotal = 'Lấy tổng các món';
  static String itemsSum(String money) => 'Tổng các món: $money';
  static const receiptTotal = 'Tổng tiền';
  static const subtotal = 'Tạm tính';
  static const discount = 'Giảm giá';
  static const jarBalanceNotEnough = 'Số dư hũ không đủ';
  static const saveReceipt = 'Lưu hóa đơn';
  static const receiptsEmpty =
      'Tháng này chưa có hóa đơn. Bấm "Quét hóa đơn" để thêm.';
  static const allCategories = 'Tất cả';
  static String monthLabel(int month, int year) => 'Tháng $month/$year';
  static const previousMonth = 'Tháng trước';
  static const nextMonth = 'Tháng sau';
  static const receiptsMonthTotal = 'Tổng hóa đơn trong tháng';
  static const receiptDetailTitle = 'Chi tiết hóa đơn';
  static const viewTransaction = 'Xem giao dịch';
  static const viewReceipt = 'Xem hóa đơn';
  static const readBy = 'Nguồn đọc';
  static String ocrSourceLabel(String source) => switch (source) {
    'gemini' => 'Google Gemini',
    'mlkit' => 'Đọc trên máy (ML Kit)',
    _ => 'Nhập tay',
  };

  // Transaction order block
  static const orderInfo = 'Thông tin đơn hàng';
  static const originalPrice = 'Giá gốc';
  static const discountPrice = 'Giá giảm';
  static const service = 'Dịch vụ';
  static const orderCode = 'Mã đơn hàng';
  static const description = 'Mô tả';

  // Settings
  static const settingsAppearance = 'Giao diện';
  static const settingsSkin = 'Skin';
  static const skinClassic = 'Classic';
  static const skinMidnight = 'Midnight';
  static const settingsTextSize = 'Cỡ chữ';
  static const textSizeSmall = 'Nhỏ';
  static const textSizeMedium = 'Vừa';
  static const textSizeLarge = 'Lớn';
  static const signOut = 'Đăng xuất';
  static const showQr = 'Mã QR nhận tiền';
  static const accountSettings = 'Cài đặt tài khoản';
  static const personalData = 'Quản lý dữ liệu cá nhân';
  static const utilities = 'Quản lý tiện ích';
  static const offersMembership = 'Ưu đãi & Thành viên';
  static const notificationSettings = 'Cài đặt thông báo';
  static const language = 'Ngôn ngữ';
  static const languageValue = 'Tiếng Việt';
  static const aboutApp = 'Thông tin chung';

  // Avatar
  static const changeAvatar = 'Đổi ảnh đại diện';
  static const removeAvatar = 'Xóa ảnh đại diện';
  static const avatarUpdated = 'Đã cập nhật ảnh đại diện.';
  static const avatarRemoved = 'Đã xóa ảnh đại diện.';
  static const avatarInvalid = 'Không đọc được ảnh này. Hãy chọn ảnh khác.';

  // Account settings
  static const profileSection = 'Thông tin cá nhân';
  static const saveName = 'Lưu tên';
  static const nameSaved = 'Đã lưu tên hiển thị.';
  static const nameUnchanged = 'Tên không thay đổi.';
  static const readOnlyHint =
      'Số điện thoại (cũng là số tài khoản) không đổi được.';
  static const changePassword = 'Đổi mật khẩu';
  static const currentPassword = 'Mật khẩu hiện tại';
  static const newPassword = 'Mật khẩu mới';
  static const confirmNewPassword = 'Nhập lại mật khẩu mới';
  static const currentPasswordWrong = 'Mật khẩu hiện tại không đúng';
  static const newPasswordSameAsOld =
      'Mật khẩu mới phải khác mật khẩu hiện tại';
  static const passwordChanged = 'Đã đổi mật khẩu.';

  // Notification settings
  static const systemNotifications = 'Thông báo hệ thống';
  static const systemNotificationsHint =
      'Hiện thông báo trên thanh trạng thái khi có giao dịch mới. Danh sách '
      'thông báo và số chưa đọc vẫn được cập nhật khi tắt.';
  static const notificationsLimitNote =
      'Ứng dụng không dùng dịch vụ đẩy (FCM): thông báo chỉ hiện khi ứng dụng '
      'đang mở (kiểm tra 15 giây/lần).';

  // About
  static String versionLabel(String version) => 'Phiên bản $version';
  static const aboutDescription =
      'Ứng dụng quản lý tiền theo "hũ": ví, hũ tiết kiệm, nạp/rút, chuyển '
      'tiền, QR, lịch sử, thông báo, quản lý hóa đơn bằng OCR. Đồ án môn '
      'Lập trình di động.';
  static const aboutLimitsTitle = 'Giới hạn & hướng dẫn demo';
  static const aboutLimits = [
    'Ngân hàng, nhà mạng và mã OTP đều là giả lập; không có tiền thật.',
    'Ngân hàng giả lập từ chối giao dịch trên 50.000.000 đ.',
    'Nạp tiền điện thoại: số kết thúc bằng 0000 sẽ bị nhà mạng giả lập từ chối (để thử giao dịch thất bại).',
    'Yêu cầu hoàn/hủy chỉ ghi nhận trạng thái, không hoàn tiền.',
    'Không có thông báo đẩy (FCM): thông báo chỉ hiện khi ứng dụng đang mở.',
    'Đọc hóa đơn dùng Google Gemini gói miễn phí: Google có thể dùng ảnh gửi lên để cải thiện sản phẩm, hãy dùng hóa đơn mẫu.',
    'Máy chủ miễn phí (Render) ngủ sau 15 phút không dùng; lần mở đầu có thể mất 30–60 giây.',
  ];

  // Refund
  static const requestRefund = 'Yêu cầu hoàn/hủy';
  static const refundSheetTitle = 'Yêu cầu hoàn/hủy giao dịch';
  static const refundSheetNote =
      'Đây là chức năng giả lập: yêu cầu được ghi nhận, giao dịch chuyển sang '
      'trạng thái "Đã yêu cầu hoàn/hủy", tiền không được hoàn ngay.';
  static const refundReason = 'Lý do (không bắt buộc)';
  static const sendRefundRequest = 'Gửi yêu cầu';
  static const refundRequested = 'Đã gửi yêu cầu hoàn/hủy.';
  static const refundRequestedAt = 'Thời điểm yêu cầu';
  static const refundReasonLabel = 'Lý do hoàn/hủy';

  // Phone top-up
  static const phoneTopupTitle = 'Nạp tiền điện thoại';
  static const phoneToTopup = 'Số điện thoại cần nạp';
  static const carrierLabel = 'Nhà mạng';
  static const carrierUnsupported = 'Đầu số không được hỗ trợ';
  static const mockCarrierNote = 'Nhà mạng giả lập';
  static const topupFaceValue = 'Mệnh giá';
  static const pickFaceValue = 'Chọn mệnh giá';
  static const payFrom = 'Thanh toán từ';
  static const confirmPhoneTopupTitle = 'Xác nhận nạp tiền điện thoại';
  static String confirmPhoneTopup(
    String money,
    String phone,
    String carrier,
    String from,
  ) => 'Nạp $money cho $phone ($carrier) từ $from.';

  static const phoneTakenMessage = 'Số điện thoại này đã được đăng ký.';

  /// Vietnamese names of the `POST /receipts` fields (for 422 details).
  static const _receiptFields = {
    'merchant': 'Tên cửa hàng',
    'purchasedAt': 'Ngày mua',
    'total': 'Tổng tiền',
    'subtotal': 'Tạm tính',
    'discount': 'Giảm giá',
    'items': 'Danh sách món',
    'category': 'Danh mục',
    'jarId': 'Hũ',
    'note': 'Ghi chú',
    'imageBase64': 'Ảnh hóa đơn',
    'rawText': 'Nội dung đọc được',
    'ocrSource': 'Nguồn đọc',
  };

  static const _receiptItemFields = {
    'name': 'tên món',
    'qty': 'số lượng',
    'unitPrice': 'đơn giá',
    'amount': 'thành tiền',
  };

  /// Error after saving a receipt. A 422 whose detail names a field
  /// (`"<path>: <reason>"` from the backend) becomes a message about that
  /// field; only known field names are used — never the raw text or values.
  /// Anything else: [errorMessage].
  static String receiptSaveError(Object error) {
    if (error is ApiException && error.statusCode == 422) {
      final detail = _receiptFieldError(error.message);
      if (detail != null) return detail;
    }
    return errorMessage(error);
  }

  static String? _receiptFieldError(String? message) {
    if (message == null) return null;
    final m = RegExp(r'^([A-Za-z]+)(?:\.(\d+)(?:\.([A-Za-z]+))?)?:\s*(.*)$')
        .firstMatch(message.trim());
    if (m == null) return null;
    final field = m[1]!;
    final reason = (m[4] ?? '').toLowerCase();
    if (field == 'purchasedAt' && reason.contains('future')) {
      return 'Ngày mua không được sau hôm nay.';
    }
    if (field == 'discount' && reason.contains('subtotal')) {
      return 'Giảm giá không được lớn hơn tạm tính.';
    }
    if (field == 'items' && m[2] != null) {
      final index = int.parse(m[2]!) + 1;
      final sub = _receiptItemFields[m[3]];
      return sub == null
          ? 'Món thứ $index không hợp lệ.'
          : 'Món thứ $index: $sub không hợp lệ.';
    }
    final label = _receiptFields[field];
    return label == null ? null : '$label không hợp lệ.';
  }

  /// Translates an error (usually an [AppException]) to a Vietnamese message.
  static String errorMessage(Object error) {
    final code = error is AppException ? error.code : null;
    return switch (code) {
      'network_error' => 'Không có kết nối mạng. Vui lòng kiểm tra và thử lại.',
      'timeout' => 'Máy chủ phản hồi quá lâu. Vui lòng thử lại.',
      'server_not_configured' =>
        'Ứng dụng chưa được cấu hình địa chỉ máy chủ (API_BASE_URL).',
      'unauthorized' ||
      'invalid_token' ||
      'token_expired' => 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
      'user_not_found' => 'Không tìm thấy hồ sơ người dùng.',
      'phone_taken' => phoneTakenMessage,
      'account_not_found' => 'Không tìm thấy tài khoản.',
      'validation_error' || 'invalid_json' => 'Dữ liệu không hợp lệ.',
      'insufficient_balance' => 'Số dư không đủ.',
      'jar_name_taken' => 'Đã có hũ trùng tên. Vui lòng chọn tên khác.',
      'jar_not_empty' =>
        'Hũ vẫn còn tiền. Hãy chuyển hết tiền ra trước khi xóa.',
      'nothing_to_sweep' => 'Các hũ đã chọn không còn tiền để gom.',
      'jar_not_found' => 'Không tìm thấy hũ. Vui lòng tải lại.',
      'plan_percent_not_100' => 'Tổng tỷ lệ các hũ phải bằng 100%.',
      'plan_not_found' => 'Bạn chưa lập kế hoạch tháng.',
      'same_source_target' => 'Nguồn và đích phải khác nhau.',
      'bank_already_linked' => 'Tài khoản/thẻ này đã được liên kết.',
      'linked_bank_limit' => 'Bạn chỉ được liên kết tối đa 10 tài khoản/thẻ.',
      'linked_bank_not_found' =>
        'Không tìm thấy tài khoản/thẻ liên kết. Vui lòng tải lại.',
      'jar_not_savings' => 'Chỉ dùng được Ví hoặc hũ tiết kiệm.',
      'not_refundable' => 'Giao dịch này không thể yêu cầu hoàn/hủy.',
      'refund_window_expired' =>
        'Đã quá 30 ngày, không thể yêu cầu hoàn/hủy giao dịch này.',
      'refund_already_requested' => 'Giao dịch này đã được yêu cầu hoàn/hủy.',
      'unsupported_carrier' => 'Đầu số này không thuộc nhà mạng được hỗ trợ.',
      'requires_recent_login' => 'Vui lòng đăng nhập lại rồi thử đổi mật khẩu.',
      'auth_failed' => 'Không thực hiện được. Vui lòng thử lại.',
      'self_transfer' => 'Không thể chuyển tiền cho chính mình.',
      'notification_not_found' => 'Không tìm thấy thông báo.',
      'receipt_unreadable' =>
        'Không đọc được hóa đơn trong ảnh. Hãy chụp lại rõ hơn hoặc nhập tay.',
      'image_too_large' => 'Ảnh quá lớn. Hãy chọn ảnh khác.',
      'payload_too_large' => 'Ảnh quá lớn. Hãy chọn ảnh khác.',
      'ocr_rate_limited' => 'Bạn quét quá nhanh hoặc đã hết lượt quét hôm nay. Vui lòng thử lại sau.',
      'ocr_quota_exceeded' => 'Dịch vụ đọc hóa đơn đã hết lượt dùng.',
      'ocr_unavailable' => 'Dịch vụ đọc hóa đơn tạm thời không dùng được.',
      'ocr_timeout' => 'Đọc hóa đơn quá lâu.',
      'ocr_offline_failed' => 'Không đọc được hóa đơn trên máy.',
      'receipt_not_found' => 'Không tìm thấy hóa đơn.',
      'transaction_not_found' => 'Không tìm thấy giao dịch.',
      'otp_invalid' => 'Mã OTP không đúng. Vui lòng thử lại.',
      'otp_expired' => 'Mã OTP đã hết hạn. Vui lòng gửi lại mã.',
      'otp_too_many_attempts' =>
        'Bạn đã nhập sai quá nhiều lần. Vui lòng gửi lại mã mới.',
      'otp_resend_too_soon' => 'Vui lòng đợi một lát rồi mới gửi lại mã.',
      'otp_not_requested' => 'Vui lòng yêu cầu mã OTP trước.',
      'too_many_attempts' =>
        'Bạn đã nhập sai quá nhiều lần. Vui lòng gửi lại mã mới.',
      'rate_limited' => 'Bạn yêu cầu mã quá nhiều lần. Vui lòng thử lại sau.',
      'reset_failed' => 'Chưa đặt lại được mật khẩu, vui lòng xin mã mới.',
      'token_revoked' => 'Mật khẩu đã được thay đổi. Vui lòng đăng nhập lại.',
      'registration_missing' => otpSessionMissing,
      'phone_not_verified' => 'Số điện thoại chưa được xác minh hoặc đã quá hạn. Vui lòng xác minh lại.',
      'phone_mismatch' => 'Tài khoản không khớp với số điện thoại.',
      // The Firebase email is internal (<phone>@...), so "email in use" means the phone.
      'email_in_use' => phoneTakenMessage,
      'invalid_credentials' => 'Số điện thoại hoặc mật khẩu không đúng.',
      'invalid_email' => emailInvalid,
      'weak_password' => 'Mật khẩu phải có ít nhất 8 ký tự, gồm cả chữ và số.',
      'too_many_requests' => 'Bạn thử quá nhiều lần. Vui lòng đợi một lát.',
      'user_disabled' => 'Tài khoản đã bị khóa.',
      _ => 'Đã có lỗi xảy ra. Vui lòng thử lại.',
    };
  }
}
