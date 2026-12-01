import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:smart_jars/data/models/app_notification.dart';
import 'package:smart_jars/data/models/bank.dart';
import 'package:smart_jars/data/models/jar.dart';
import 'package:smart_jars/data/models/linked_bank.dart';
import 'package:smart_jars/data/models/money_transaction.dart';
import 'package:smart_jars/data/models/otp_challenge.dart';
import 'package:smart_jars/data/models/plan.dart';
import 'package:smart_jars/data/models/receipt.dart';
import 'package:smart_jars/data/models/user_profile.dart';
import 'package:smart_jars/data/repositories/auth_repository.dart';
import 'package:smart_jars/data/repositories/bank_transfer_repository.dart';
import 'package:smart_jars/data/repositories/expense_repository.dart';
import 'package:smart_jars/data/repositories/jar_repository.dart';
import 'package:smart_jars/data/repositories/linked_bank_repository.dart';
import 'package:smart_jars/data/repositories/notification_repository.dart';
import 'package:smart_jars/data/repositories/otp_repository.dart';
import 'package:smart_jars/data/repositories/phone_topup_repository.dart';
import 'package:smart_jars/data/repositories/plan_repository.dart';
import 'package:smart_jars/data/repositories/stats_repository.dart';
import 'package:smart_jars/data/repositories/receipt_repository.dart';
import 'package:smart_jars/data/repositories/transaction_repository.dart';
import 'package:smart_jars/data/repositories/transfer_repository.dart';
import 'package:smart_jars/data/repositories/user_repository.dart';
import 'package:smart_jars/data/services/api_client.dart';
import 'package:smart_jars/data/services/local_notification_service.dart';
import 'package:smart_jars/data/services/receipt_scanner.dart';

class MockHttpClient extends Mock implements http.Client {}

class MockApiClient extends Mock implements ApiClient {}

class MockAuthRepository extends Mock implements AuthRepository {}

class MockUserRepository extends Mock implements UserRepository {}

class FakeBaseRequest extends Fake implements http.BaseRequest {}

http.StreamedResponse jsonResponse(int status, Object? body) =>
    http.StreamedResponse(
      Stream.value(utf8.encode(body == null ? '' : jsonEncode(body))),
      status,
    );

const testProfile = UserProfile(
  uid: 'uid-1',
  displayName: 'Nguyễn Văn A',
  email: 'a@example.com',
  phone: '0912345678',
  accountNo: '0912345678',
  walletBalance: 0,
);

/// An [AuthRepository] mock with a quiet auth state stream and no current user.
MockAuthRepository signedOutAuth() {
  final auth = MockAuthRepository();
  when(() => auth.authStateChanges()).thenAnswer((_) => const Stream.empty());
  when(() => auth.currentUser).thenReturn(null);
  when(() => auth.signOut()).thenAnswer((_) async {});
  when(() => auth.deleteCurrentUser()).thenAnswer((_) async {});
  return auth;
}

class MockOtpRepository extends Mock implements OtpRepository {}

const testChallenge = OtpChallenge(
  expiresIn: Duration(minutes: 5),
  resendAfter: Duration(seconds: 30),
  demoCode: '042917',
);

class MockJarRepository extends Mock implements JarRepository {}

class MockExpenseRepository extends Mock implements ExpenseRepository {}

const testJars = [
  Jar(
    id: 'jar-1',
    name: 'Thiết yếu',
    icon: 'essentials',
    color: '#2E7D32',
    balance: 300000,
    isSavings: false,
    order: 0,
  ),
  Jar(
    id: 'jar-2',
    name: 'Du lịch',
    icon: 'travel',
    color: '#0277BD',
    balance: 0,
    isSavings: true,
    order: 1,
  ),
];

const testTransaction = MoneyTransaction(
  id: 'tx-1',
  code: 'SJ261121ABC123',
  type: 'jarTransfer',
  title: 'Chuyển từ Ví sang hũ Du lịch',
  amount: 200000,
  direction: 'internal',
  status: 'success',
  source: TxParty(kind: 'wallet', label: 'Ví'),
  target: TxParty(kind: 'jar', id: 'jar-2', label: 'Du lịch'),
);

class MockLinkedBankRepository extends Mock implements LinkedBankRepository {}

class MockBankTransferRepository extends Mock
    implements BankTransferRepository {}

class MockTransactionRepository extends Mock implements TransactionRepository {}

const testBank = Bank(
  bin: '970436',
  code: 'VCB',
  shortName: 'Vietcombank',
  name: 'Ngân hàng TMCP Ngoại Thương Việt Nam',
  logo: 'https://cdn.vietqr.io/img/VCB.png',
);

const testLinkedBank = LinkedBank(
  id: 'bank-1',
  bankBin: '970436',
  bankShortName: 'Vietcombank',
  accountMasked: '****6789',
  holderName: 'NGUYEN VAN A',
);

final testTopup = MoneyTransaction(
  id: 'tx-topup',
  code: 'SJ261121TOPUP1',
  type: 'topup',
  title: 'Nạp tiền vào Ví từ Vietcombank',
  amount: 1000000,
  direction: 'in',
  status: 'success',
  createdAt: DateTime.utc(2026, 11, 21, 3),
  source: const TxParty(
    kind: 'bank',
    id: 'bank-1',
    label: 'Vietcombank ****6789',
  ),
  target: const TxParty(kind: 'wallet', label: 'Ví'),
);

class MockTransferRepository extends Mock implements TransferRepository {}

class MockNotificationRepository extends Mock
    implements NotificationRepository {}

/// Records the system notifications instead of showing them.
class FakeLocalNotificationService implements LocalNotificationService {
  final shown = <({int id, String title, String body, String? payload})>[];
  int permissionRequests = 0;

  @override
  Future<void> init({void Function(String? payload)? onTap}) async {}

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return true;
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async => shown.add((id: id, title: title, body: body, payload: payload));
}

/// An [AuthRepository] mock with a signed-in Firebase user (`restore()` then
/// loads the profile from the user repository).
MockAuthRepository signedInAuth() {
  final auth = signedOutAuth();
  when(() => auth.currentUser).thenReturn(const AuthUser(uid: 'uid-1'));
  return auth;
}

AppNotification testNotification(
  String id, {
  bool read = false,
  String? txId,
  String title = 'Nhận tiền',
  String body = 'Bạn nhận 200.000 đ từ Trần Thị B (0987654321).',
  String type = 'transaction',
}) => AppNotification(
  id: id,
  title: title,
  body: body,
  read: read,
  createdAt: DateTime.utc(2026, 11, 22, 3),
  txId: txId,
  type: type,
);

final testP2pIn = MoneyTransaction(
  id: 'tx-in',
  code: 'SJ261122P2PIN1',
  type: 'p2pIn',
  title: 'Nhận tiền từ Trần Thị B',
  amount: 200000,
  direction: 'in',
  status: 'success',
  createdAt: DateTime.utc(2026, 11, 22, 3),
  source: const TxParty(kind: 'user', id: '0987654321', label: 'Trần Thị B'),
  target: const TxParty(kind: 'wallet', label: 'Ví'),
);

final testP2pOut = MoneyTransaction(
  id: 'tx-out',
  code: 'SJ261122P2POUT',
  type: 'p2pOut',
  title: 'Chuyển tiền đến Trần Thị B',
  amount: 100000,
  direction: 'out',
  status: 'success',
  createdAt: DateTime.utc(2026, 11, 22, 4),
  source: const TxParty(kind: 'wallet', label: 'Ví'),
  target: const TxParty(kind: 'user', id: '0987654321', label: 'Trần Thị B'),
);

class MockReceiptRepository extends Mock implements ReceiptRepository {}

/// Answers [result] (a [ReceiptDraft]) or throws it (anything else); can be
/// held with [gate] to test "Hủy" while reading.
class FakeReceiptScanner implements ReceiptScanner {
  FakeReceiptScanner(this.result);

  Object result;
  Completer<void>? gate;
  int calls = 0;

  @override
  Future<ReceiptDraft> scan(ReceiptPhoto photo) async {
    calls++;
    if (gate != null) await gate!.future;
    final r = result;
    if (r is ReceiptDraft) return r;
    throw r;
  }
}

class FakePhotoPicker implements PhotoPicker {
  FakePhotoPicker([this.photo]);

  ReceiptPhoto? photo;
  final sources = <ImageSource>[];

  @override
  Future<ReceiptPhoto?> pick(ImageSource source) async {
    sources.add(source);
    return photo;
  }
}

final testPhoto = ReceiptPhoto(
  path: 'receipt.jpg',
  bytes: Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3]),
);

final testDraft = ReceiptDraft(
  merchant: 'Highlands Coffee',
  purchasedAt: DateTime(2026, 11, 20),
  total: 95000,
  subtotal: 105000,
  discount: 10000,
  items: const [
    ReceiptItem(name: 'Phin Sữa Đá', qty: 2, unitPrice: 35000, amount: 70000),
    ReceiptItem(name: 'Bánh mì que', qty: 1, unitPrice: 35000, amount: 35000),
  ],
  category: 'food',
  rawText: 'HIGHLANDS COFFEE',
  ocrSource: OcrSource.gemini,
);

final testReceipt = Receipt(
  id: 'r-1',
  merchant: 'Highlands Coffee',
  purchasedAt: DateTime(2026, 11, 20),
  total: 95000,
  subtotal: 105000,
  discount: 10000,
  items: const [
    ReceiptItem(name: 'Phin Sữa Đá', qty: 2, unitPrice: 35000, amount: 70000),
  ],
  category: 'food',
  jarId: 'jar-1',
  txId: 'tx-receipt',
  ocrSource: OcrSource.gemini,
  hasImage: true,
);

final testReceiptTx = MoneyTransaction(
  id: 'tx-receipt',
  code: 'SJ261120RCPT01',
  type: 'expense',
  title: 'Thanh toán Highlands Coffee',
  amount: 95000,
  direction: 'out',
  status: 'success',
  createdAt: DateTime.utc(2026, 11, 20, 5),
  source: const TxParty(kind: 'jar', id: 'jar-1', label: 'Thiết yếu'),
  target: const TxParty(kind: 'merchant', label: 'Highlands Coffee'),
  category: 'food',
  receiptId: 'r-1',
  order: const TxOrder(
    originalPrice: 105000,
    discount: 10000,
    service: 'Ăn uống',
    description: 'Phin Sữa Đá x2, Bánh mì que x1',
  ),
);

class MockPhoneTopupRepository extends Mock implements PhoneTopupRepository {}

class MockPlanRepository extends Mock implements PlanRepository {}

class MockStatsRepository extends Mock implements StatsRepository {}

/// The saved plan for [testJars]: 10.000.000 đ, Thiết yếu 60% (spending),
/// Du lịch 40% (savings).
const testPlan = Plan(
  exists: true,
  income: 10000000,
  percentTotal: 100,
  items: [
    PlanItem(
      jarId: 'jar-1',
      jarName: 'Thiết yếu',
      icon: 'essentials',
      color: '#2E7D32',
      isSavings: false,
      percent: 60,
      amount: 6000000,
    ),
    PlanItem(
      jarId: 'jar-2',
      jarName: 'Du lịch',
      icon: 'travel',
      color: '#0277BD',
      isSavings: true,
      percent: 40,
      amount: 4000000,
    ),
  ],
);

/// Progress for [testPlan]: Thiết yếu spent 4.800.000 of 6.000.000 (80%).
const testProgress = PlanProgress(
  month: '2026-11',
  hasPlan: true,
  income: 10000000,
  percentTotal: 100,
  totals: PlanTotals(
    spendingPlanned: 6000000,
    spendingUsed: 4800000,
    spendingRemaining: 1200000,
    savingsPlanned: 4000000,
    savingsSaved: 1000000,
  ),
  items: [
    PlanProgressItem(
      jarId: 'jar-1',
      jarName: 'Thiết yếu',
      icon: 'essentials',
      color: '#2E7D32',
      isSavings: false,
      percent: 60,
      planned: 6000000,
      used: 4800000,
      remaining: 1200000,
      usedPercent: 80,
      status: PlanStatus.warning,
    ),
    PlanProgressItem(
      jarId: 'jar-2',
      jarName: 'Du lịch',
      icon: 'travel',
      color: '#0277BD',
      isSavings: true,
      percent: 40,
      planned: 4000000,
      saved: 1000000,
      savedPercent: 25,
    ),
  ],
);

const testNoProgress = PlanProgress(
  month: '2026-11',
  hasPlan: false,
  percentTotal: 0,
  totals: PlanTotals(),
  items: [],
);

/// Defaults the server returns before a plan is saved, for [testJars].
const testDefaultPlan = Plan(
  exists: false,
  percentTotal: 65,
  items: [
    PlanItem(
      jarId: 'jar-1',
      jarName: 'Thiết yếu',
      icon: 'essentials',
      color: '#2E7D32',
      isSavings: false,
      percent: 55,
    ),
    PlanItem(
      jarId: 'jar-2',
      jarName: 'Du lịch',
      icon: 'travel',
      color: '#0277BD',
      isSavings: true,
      percent: 10,
    ),
  ],
);
