import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/env.dart';
import 'repositories/auth_repository.dart';
import 'repositories/bank_transfer_repository.dart';
import 'repositories/expense_repository.dart';
import 'repositories/jar_repository.dart';
import 'repositories/linked_bank_repository.dart';
import 'repositories/notification_repository.dart';
import 'repositories/otp_repository.dart';
import 'repositories/phone_topup_repository.dart';
import 'repositories/plan_repository.dart';
import 'repositories/stats_repository.dart';
import 'repositories/receipt_repository.dart';
import 'repositories/transaction_repository.dart';
import 'repositories/transfer_repository.dart';
import 'repositories/user_repository.dart';
import 'services/api_client.dart';
import 'services/bank_api_service.dart';
import 'services/image_compress.dart';
import 'services/local_notification_service.dart';
import 'services/mlkit_receipt_scanner.dart';
import 'services/prefs_service.dart';
import 'services/receipt_scanner.dart';

/// Overridden in `main()` with the loaded instance.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Override sharedPreferencesProvider'),
);

final prefsServiceProvider = Provider<PrefsService>(
  (ref) => PrefsService(ref.watch(sharedPreferencesProvider)),
);

final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => FirebaseAuthRepository(FirebaseAuth.instance),
);

final apiClientProvider = Provider<ApiClient>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  return ApiClient(
    baseUrl: Env.apiBaseUrl,
    httpClient: ref.watch(httpClientProvider),
    tokenProvider: ({bool forceRefresh = false}) =>
        auth.idToken(forceRefresh: forceRefresh),
  );
});

final userRepositoryProvider = Provider<UserRepository>(
  (ref) => ApiUserRepository(ref.watch(apiClientProvider)),
);

final otpRepositoryProvider = Provider<OtpRepository>(
  (ref) => ApiOtpRepository(ref.watch(apiClientProvider)),
);

final jarRepositoryProvider = Provider<JarRepository>(
  (ref) => ApiJarRepository(ref.watch(apiClientProvider)),
);

final statsRepositoryProvider = Provider<StatsRepository>(
  (ref) => ApiStatsRepository(ref.watch(apiClientProvider)),
);

final planRepositoryProvider = Provider<PlanRepository>(
  (ref) => ApiPlanRepository(ref.watch(apiClientProvider)),
);

final expenseRepositoryProvider = Provider<ExpenseRepository>(
  (ref) => ApiExpenseRepository(ref.watch(apiClientProvider)),
);

final linkedBankRepositoryProvider = Provider<LinkedBankRepository>(
  (ref) => ApiLinkedBankRepository(ref.watch(apiClientProvider)),
);

final bankTransferRepositoryProvider = Provider<BankTransferRepository>(
  (ref) => ApiBankTransferRepository(ref.watch(apiClientProvider)),
);

final transactionRepositoryProvider = Provider<TransactionRepository>(
  (ref) => ApiTransactionRepository(ref.watch(apiClientProvider)),
);

/// VietQR bank list (public API called by the app, cached in preferences).
final bankApiServiceProvider = Provider<BankApiService>(
  (ref) => BankApiService(
    httpClient: ref.watch(httpClientProvider),
    preferences: ref.watch(prefsServiceProvider),
  ),
);

final transferRepositoryProvider = Provider<TransferRepository>(
  (ref) => ApiTransferRepository(ref.watch(apiClientProvider)),
);

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => ApiNotificationRepository(ref.watch(apiClientProvider)),
);

/// System notifications shown by the app (initialized in `main()`).
final localNotificationServiceProvider = Provider<LocalNotificationService>(
  (ref) => PluginLocalNotificationService(),
);

final receiptRepositoryProvider = Provider<ReceiptRepository>(
  (ref) => ApiReceiptRepository(ref.watch(apiClientProvider)),
);

/// Gemini through the backend.
final remoteReceiptScannerProvider = Provider<ReceiptScanner>(
  (ref) => RemoteReceiptScanner(ref.watch(receiptRepositoryProvider)),
);

/// On-device fallback (ML Kit).
final offlineReceiptScannerProvider = Provider<ReceiptScanner>(
  (ref) => MlKitReceiptScanner(),
);

final photoPickerProvider = Provider<PhotoPicker>(
  (ref) => ImagePickerPhotoPicker(),
);

/// Shrinks the photo stored with a receipt (JPEG ≤ 600 px, ≤ 300 KB).
final imageCompressorProvider = Provider<ImageCompressor>(
  (ref) => compressForStorageInBackground,
);

final phoneTopupRepositoryProvider = Provider<PhoneTopupRepository>(
  (ref) => ApiPhoneTopupRepository(ref.watch(apiClientProvider)),
);

/// Shrinks a new avatar (square 256 px JPEG). Replaceable in tests.
final avatarCompressorProvider = Provider<ImageCompressor>(
  (ref) => compressAvatarInBackground,
);
