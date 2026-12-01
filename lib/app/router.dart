// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/models/money_transaction.dart';
import '../data/models/plan.dart';
import '../features/auth/providers.dart';
import '../features/expenses/screens/expense_screen.dart';
import '../features/history/screens/transaction_detail_screen.dart';
import '../features/jars/screens/jar_transfer_screen.dart';
import '../features/plan/screens/distribute_result_screen.dart';
import '../features/plan/screens/plan_edit_screen.dart';
import '../features/plan/screens/plan_screen.dart';
import '../features/stats/screens/stats_screen.dart';
import '../features/linked_banks/screens/link_bank_screen.dart';
import '../features/linked_banks/screens/linked_banks_screen.dart';
import '../features/notifications/screens/notifications_screen.dart';
import '../data/models/receipt.dart';
import '../features/receipts/screens/receipt_detail_screen.dart';
import '../features/receipts/screens/receipt_review_screen.dart';
import '../features/receipts/screens/receipt_scan_screen.dart';
import '../features/receipts/screens/receipts_screen.dart';
import '../features/phone_topup/screens/phone_topup_screen.dart';
import '../features/receive/screens/receive_screen.dart';
import '../features/settings/screens/about_screen.dart';
import '../features/settings/screens/account_settings_screen.dart';
import '../features/settings/screens/notification_settings_screen.dart';
import '../features/search/screens/search_screen.dart';
import '../features/transfer/screens/transfer_screen.dart';
import '../features/topup/screens/topup_withdraw_screen.dart';
import '../shared/widgets/result_screen.dart';
import '../features/auth/screens/forgot_password_screen.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/auth/screens/otp_screen.dart';
import '../features/auth/screens/register_screen.dart';
import '../features/history/screens/history_screen.dart';
import '../features/home/screens/home_screen.dart';
import '../features/jars/screens/jars_screen.dart';
import '../features/scan/screens/scan_screen.dart';
import '../features/settings/screens/settings_screen.dart';
import '../features/startup/screens/splash_screen.dart';
import 'main_shell.dart';

abstract final class Routes {
  static const splash = '/splash';
  static const login = '/login';
  static const register = '/register';
  static const registerOtp = '/register/otp';

  /// `extra` (optional): the phone typed on the login screen.
  static const forgotPassword = '/forgot-password';
  static const home = '/home';
  static const jars = '/jars';
  static const scan = '/scan';
  static const history = '/history';
  static const settings = '/settings';
  static const jarTransfer = '/jar-transfer';
  static const stats = '/stats';
  static const plan = '/plan';
  static const planEdit = '/plan/edit';

  /// `extra`: the [Distribution] just made.
  static const planResult = '/plan/result';
  static const expense = '/expense';

  /// `?tab=withdraw` opens the Rút tiền tab.
  static const topupWithdraw = '/topup-withdraw';
  static const linkedBanks = '/linked-banks';

  /// Pops with the new `LinkedBank`.
  static const linkBank = '/linked-banks/new';

  /// `extra` (optional): the [MoneyTransaction] to show while loading.
  static String transactionDetail(String id) =>
      '/transactions/${Uri.encodeComponent(id)}';

  /// `extra`: the [MoneyTransaction] to show.
  static const result = '/result';

  /// Query: `acc` (recipient account number), `bankBin` (receiving bank),
  /// `to=bank` (bank tab). See [transferTo].
  static const transfer = '/transfer';
  static const receive = '/receive';
  static const notifications = '/notifications';
  static const search = '/search';

  static const phoneTopup = '/phone-topup';
  static const accountSettings = '/account';
  static const notificationSettings = '/notification-settings';
  static const about = '/about';

  /// Receipts of a month.
  static const receipts = '/receipts';
  static const receiptScan = '/receipts/scan';

  /// `extra`: [ReceiptReviewArgs].
  static const receiptReview = '/receipts/review';

  /// `extra` (optional): the [Receipt] from the list.
  static String receiptDetail(String id) =>
      '/receipts/${Uri.encodeComponent(id)}';

  static String transferTo({
    String? accountNo,
    String? bankBin,
    bool toBank = false,
  }) {
    final query = {
      'acc': ?accountNo,
      'bankBin': ?bankBin,
      if (toBank) 'to': 'bank',
    };
    return query.isEmpty
        ? transfer
        : Uri(path: transfer, queryParameters: query).toString();
  }
}

/// Where the app should go for [location] given the session [status];
/// null means stay.
String? redirectFor(SessionStatus status, String location) {
  final onAuthPage =
      location == Routes.login ||
      location == Routes.register ||
      location == Routes.registerOtp ||
      location == Routes.forgotPassword;
  switch (status) {
    case SessionStatus.unknown:
      return location == Routes.splash ? null : Routes.splash;
    case SessionStatus.signedOut:
      return onAuthPage ? null : Routes.login;
    case SessionStatus.signedIn:
      return (onAuthPage || location == Routes.splash) ? Routes.home : null;
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<SessionStatus>(SessionStatus.unknown);
  ref.listen(
    sessionProvider.select((s) => s.status),
    (_, status) => refresh.value = status,
  );

  final router = GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    redirect: (context, state) =>
        redirectFor(ref.read(sessionProvider).status, state.matchedLocation),
    routes: [
      GoRoute(
        path: Routes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: Routes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: Routes.forgotPassword,
        builder: (context, state) => ForgotPasswordScreen(
          initialPhone: state.extra is String ? state.extra! as String : null,
        ),
      ),
      GoRoute(
        path: Routes.register,
        builder: (context, state) => const RegisterScreen(),
        routes: [
          GoRoute(path: 'otp', builder: (context, state) => const OtpScreen()),
        ],
      ),
      // Full-screen flows above the tabs (no bottom bar).
      GoRoute(
        path: Routes.jarTransfer,
        builder: (context, state) => const JarTransferScreen(),
      ),
      GoRoute(
        path: Routes.stats,
        builder: (context, state) => const StatsScreen(),
      ),
      GoRoute(
        path: Routes.plan,
        builder: (context, state) => const PlanScreen(),
      ),
      GoRoute(
        path: Routes.planEdit,
        builder: (context, state) => const PlanEditScreen(),
      ),
      GoRoute(
        path: Routes.planResult,
        builder: (context, state) =>
            DistributeResultScreen(distribution: state.extra! as Distribution),
      ),
      GoRoute(
        path: Routes.expense,
        builder: (context, state) => const ExpenseScreen(),
      ),
      GoRoute(
        path: Routes.topupWithdraw,
        builder: (context, state) => TopupWithdrawScreen(
          initialTab: state.uri.queryParameters['tab'] == 'withdraw' ? 1 : 0,
        ),
      ),
      GoRoute(
        path: Routes.linkedBanks,
        builder: (context, state) => const LinkedBanksScreen(),
        routes: [
          GoRoute(
            path: 'new',
            builder: (context, state) => const LinkBankScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/transactions/:id',
        builder: (context, state) => TransactionDetailScreen(
          id: state.pathParameters['id']!,
          initial: state.extra is MoneyTransaction
              ? state.extra! as MoneyTransaction
              : null,
        ),
      ),
      GoRoute(
        path: Routes.transfer,
        builder: (context, state) {
          final query = state.uri.queryParameters;
          return TransferScreen(
            initialAccountNo: query['acc'],
            initialBankBin: query['bankBin'],
            toBank: query['to'] == 'bank',
          );
        },
      ),
      GoRoute(
        path: Routes.receive,
        builder: (context, state) => const ReceiveScreen(),
      ),
      GoRoute(
        path: Routes.notifications,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: Routes.search,
        builder: (context, state) => const SearchScreen(),
      ),
      GoRoute(
        path: Routes.phoneTopup,
        builder: (context, state) => const PhoneTopupScreen(),
      ),
      GoRoute(
        path: Routes.accountSettings,
        builder: (context, state) => const AccountSettingsScreen(),
      ),
      GoRoute(
        path: Routes.notificationSettings,
        builder: (context, state) => const NotificationSettingsScreen(),
      ),
      GoRoute(
        path: Routes.about,
        builder: (context, state) => const AboutScreen(),
      ),
      GoRoute(
        path: Routes.receipts,
        builder: (context, state) => const ReceiptsScreen(),
        routes: [
          // Static paths before ':id'.
          GoRoute(
            path: 'scan',
            builder: (context, state) => const ReceiptScanScreen(),
          ),
          GoRoute(
            path: 'review',
            redirect: (context, state) =>
                state.extra is ReceiptReviewArgs ? null : Routes.home,
            builder: (context, state) =>
                ReceiptReviewScreen(args: state.extra! as ReceiptReviewArgs),
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) => ReceiptDetailScreen(
              id: state.pathParameters['id']!,
              initial: state.extra is Receipt ? state.extra! as Receipt : null,
            ),
          ),
        ],
      ),
      GoRoute(
        path: Routes.result,
        redirect: (context, state) =>
            state.extra is MoneyTransaction ? null : Routes.home,
        builder: (context, state) =>
            ResultScreen(transaction: state.extra! as MoneyTransaction),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => MainShell(navigationShell: shell),
        branches: [
          _branch(Routes.home, const HomeScreen()),
          _branch(Routes.jars, const JarsScreen()),
          _branch(Routes.scan, const ScanScreen()),
          _branch(Routes.history, const HistoryScreen()),
          _branch(Routes.settings, const SettingsScreen()),
        ],
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

StatefulShellBranch _branch(String path, Widget screen) => StatefulShellBranch(
  routes: [GoRoute(path: path, builder: (context, state) => screen)],
);
