// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_jars/app/router.dart';
import 'package:smart_jars/app/skins/app_skin.dart';
import 'package:smart_jars/core/app_info.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/core/strings.dart';
import 'package:smart_jars/data/models/app_notification.dart';
import 'package:smart_jars/data/models/money_transaction.dart';
import 'package:smart_jars/data/models/transfer_endpoint.dart';
import 'package:smart_jars/data/providers.dart';
import 'package:smart_jars/features/auth/providers.dart';
import 'package:smart_jars/features/history/screens/transaction_detail_screen.dart';
import 'package:smart_jars/features/notifications/providers.dart';
import 'package:smart_jars/features/phone_topup/screens/phone_topup_screen.dart';
import 'package:smart_jars/features/settings/screens/about_screen.dart';
import 'package:smart_jars/features/settings/screens/account_settings_screen.dart';
import 'package:smart_jars/features/settings/screens/notification_settings_screen.dart';
import 'package:smart_jars/features/settings/screens/settings_screen.dart';
import 'package:smart_jars/shared/widgets/result_screen.dart';

import '../helpers/mocks.dart';

/// Phase 6: settings, account, notifications, about, refund request, phone
/// top-up — and a smoke run of the main screens under both skins.
void main() {
  late MockJarRepository jars;
  late MockUserRepository users;
  late MockAuthRepository auth;
  late MockTransactionRepository transactions;
  late MockPhoneTopupRepository topups;
  late MockNotificationRepository notifications;
  late MockLinkedBankRepository linked;
  late FakeLocalNotificationService local;
  late FakePhotoPicker picker;
  late ProviderContainer container;

  final now = DateTime.utc(2026, 11, 23, 3);
  final profile = testProfile.copyWith(walletBalance: 500000);

  MoneyTransaction refunded(MoneyTransaction tx, String? reason) =>
      MoneyTransaction.fromMap({
        ...tx.toMap(),
        'status': 'refundRequested',
        'refundRequestedAt': now.toIso8601String(),
        'refundReason': reason,
      });

  setUpAll(() {
    registerFallbackValue(const WalletEndpoint());
  });

  setUp(() async {
    jars = MockJarRepository();
    users = MockUserRepository();
    auth = signedInAuth();
    transactions = MockTransactionRepository();
    topups = MockPhoneTopupRepository();
    notifications = MockNotificationRepository();
    linked = MockLinkedBankRepository();
    local = FakeLocalNotificationService();
    picker = FakePhotoPicker(testPhoto);
    when(() => jars.listJars()).thenAnswer((_) async => testJars);
    when(() => linked.listLinkedBanks()).thenAnswer((_) async => []);
    when(() => users.getMe()).thenAnswer((_) async => profile);
    when(
      () => users.updateMe(
        displayName: any(named: 'displayName'),
        avatarBase64: any(named: 'avatarBase64'),
        clearAvatar: any(named: 'clearAvatar'),
      ),
    ).thenAnswer(
      (_) async => profile.copyWith(
        avatarBase64: base64Encode(
          img.encodeJpg(img.Image(width: 8, height: 8)),
        ),
      ),
    );
    when(() => transactions.getTransaction(any()))
        .thenAnswer((_) async => testP2pOut);
    when(() => transactions.history()).thenThrow(const NetworkException());
    when(() => notifications.list()).thenAnswer(
      (_) async => const NotificationList(unreadCount: 0, items: []),
    );
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        jarRepositoryProvider.overrideWithValue(jars),
        linkedBankRepositoryProvider.overrideWithValue(linked),
        userRepositoryProvider.overrideWithValue(users),
        authRepositoryProvider.overrideWithValue(auth),
        transactionRepositoryProvider.overrideWithValue(transactions),
        phoneTopupRepositoryProvider.overrideWithValue(topups),
        notificationRepositoryProvider.overrideWithValue(notifications),
        localNotificationServiceProvider.overrideWithValue(local),
        photoPickerProvider.overrideWithValue(picker),
        avatarCompressorProvider.overrideWithValue(
          (bytes) async =>
              Uint8List.fromList(img.encodeJpg(img.Image(width: 8, height: 8))),
        ),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    await container.read(sessionProvider.notifier).restore();
  });

  Future<void> pumpAt(
    WidgetTester tester,
    String location, {
    Object? extra,
    AppSkin skin = AppSkin.classic,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: location,
      initialExtra: extra,
      routes: [
        GoRoute(
          path: Routes.settings,
          builder: (_, _) => const SettingsScreen(),
        ),
        GoRoute(
          path: Routes.accountSettings,
          builder: (_, _) => const AccountSettingsScreen(),
        ),
        GoRoute(
          path: Routes.notificationSettings,
          builder: (_, _) => const NotificationSettingsScreen(),
        ),
        GoRoute(path: Routes.about, builder: (_, _) => const AboutScreen()),
        GoRoute(
          path: Routes.receive,
          builder: (_, _) => const Scaffold(body: Text('RECEIVE')),
        ),
        GoRoute(
          path: Routes.linkedBanks,
          builder: (_, _) => const Scaffold(body: Text('LINKED')),
        ),
        GoRoute(
          path: Routes.receipts,
          builder: (_, _) => const Scaffold(body: Text('RECEIPTS')),
        ),
        GoRoute(
          path: Routes.phoneTopup,
          builder: (_, _) => const PhoneTopupScreen(),
        ),
        GoRoute(
          path: '/transactions/:id',
          builder: (_, state) => TransactionDetailScreen(
            id: state.pathParameters['id']!,
            initial: state.extra as MoneyTransaction?,
          ),
        ),
        GoRoute(
          path: Routes.result,
          builder: (_, state) =>
              ResultScreen(transaction: state.extra! as MoneyTransaction),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(theme: skin.theme, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  group('Settings', () {
    testWidgets('items in the SPEC order; cut items say "Sắp ra mắt"', (
      tester,
    ) async {
      await pumpAt(tester, Routes.settings);
      final order = [
        S.accountSettings,
        S.linkedBanksTitle,
        S.personalData,
        S.utilities,
        S.offersMembership,
        S.receiptsTitle,
        S.notificationSettings,
        S.language,
        S.settingsTextSize,
        S.aboutApp,
        S.signOut,
      ];
      var lastY = double.negativeInfinity;
      for (final label in order) {
        await reveal(tester, find.text(label));
        final y =
            tester.getTopLeft(find.text(label)).dy +
            tester
                .state<ScrollableState>(find.byType(Scrollable).first)
                .position
                .pixels;
        expect(y, greaterThan(lastY), reason: label);
        lastY = y;
      }

      for (final label in [S.personalData, S.offersMembership, S.language]) {
        await reveal(tester, find.text(label));
        await tester.tap(find.text(label));
        await tester.pump();
        expect(find.text(S.comingSoon), findsOneWidget, reason: label);
        ScaffoldMessenger.of(tester.element(find.byType(SettingsScreen)))
            .removeCurrentSnackBar();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('QR button opens "Nhận tiền"', (tester) async {
      await pumpAt(tester, Routes.settings);
      await tester.tap(find.byTooltip(S.showQr));
      await tester.pumpAndSettle();
      expect(find.text('RECEIVE'), findsOneWidget);
    });

    testWidgets('avatar: gallery photo is compressed and saved', (
      tester,
    ) async {
      await pumpAt(tester, Routes.settings);
      expect(find.byKey(const ValueKey('avatar-initial')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('settings-avatar')));
      await tester.pumpAndSettle();
      expect(find.text(S.removeAvatar), findsNothing); // no avatar yet
      await tester.tap(find.text(S.pickFromGallery));
      await tester.pumpAndSettle();

      verify(() => users.updateMe(avatarBase64: any(named: 'avatarBase64')))
          .called(1);
      expect(find.text(S.avatarUpdated), findsOneWidget);
      expect(find.byKey(const ValueKey('avatar-photo')), findsWidgets);
    });
  });

  group('Account settings', () {
    testWidgets('saves a new display name', (tester) async {
      await pumpAt(tester, Routes.accountSettings);
      expect(find.text(profile.phone), findsWidgets);
      await tester.enterText(field(S.fieldDisplayName), 'Nguyễn Văn B');
      await tester.tap(find.text(S.saveName));
      await tester.pumpAndSettle();
      verify(() => users.updateMe(displayName: 'Nguyễn Văn B')).called(1);
      expect(find.text(S.nameSaved), findsOneWidget);
    });

    testWidgets('password: confirmation mismatch is caught in the form', (
      tester,
    ) async {
      await pumpAt(tester, Routes.accountSettings);
      await tester.enterText(field(S.currentPassword), 'matkhau1');
      await tester.enterText(field(S.newPassword), 'matkhau2');
      await tester.enterText(field(S.confirmNewPassword), 'matkhau3');
      await reveal(tester, find.widgetWithText(FilledButton, S.changePassword));
      await tester.tap(find.widgetWithText(FilledButton, S.changePassword));
      await tester.pumpAndSettle();
      expect(find.text(S.confirmPasswordMismatch), findsOneWidget);
      verifyNever(
        () => auth.changePassword(
          currentPassword: any(named: 'currentPassword'),
          newPassword: any(named: 'newPassword'),
        ),
      );
    });

    testWidgets('password: wrong current password shown on its field', (
      tester,
    ) async {
      when(
        () => auth.changePassword(
          currentPassword: any(named: 'currentPassword'),
          newPassword: any(named: 'newPassword'),
        ),
      ).thenThrow(const AuthException('invalid_credentials'));
      await pumpAt(tester, Routes.accountSettings);
      await tester.enterText(field(S.currentPassword), 'saimatkhau1');
      await tester.enterText(field(S.newPassword), 'matkhau2');
      await tester.enterText(field(S.confirmNewPassword), 'matkhau2');
      await reveal(tester, find.widgetWithText(FilledButton, S.changePassword));
      await tester.tap(find.widgetWithText(FilledButton, S.changePassword));
      await tester.pumpAndSettle();
      expect(find.text(S.currentPasswordWrong), findsOneWidget);
    });

    testWidgets('password: success clears the fields', (tester) async {
      when(
        () => auth.changePassword(
          currentPassword: any(named: 'currentPassword'),
          newPassword: any(named: 'newPassword'),
        ),
      ).thenAnswer((_) async {});
      await pumpAt(tester, Routes.accountSettings);
      await tester.enterText(field(S.currentPassword), 'matkhau1');
      await tester.enterText(field(S.newPassword), 'matkhau2');
      await tester.enterText(field(S.confirmNewPassword), 'matkhau2');
      await reveal(tester, find.widgetWithText(FilledButton, S.changePassword));
      await tester.tap(find.widgetWithText(FilledButton, S.changePassword));
      await tester.pumpAndSettle();
      verify(
        () => auth.changePassword(
          currentPassword: 'matkhau1',
          newPassword: 'matkhau2',
        ),
      ).called(1);
      expect(find.text(S.passwordChanged), findsOneWidget);
      expect(find.text('matkhau2'), findsNothing);
    });
  });

  testWidgets('Notification settings switch is saved; turning on asks again', (
    tester,
  ) async {
    await pumpAt(tester, Routes.notificationSettings);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(
      container.read(prefsServiceProvider).systemNotificationsEnabled,
      isFalse,
    );
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(
      container.read(prefsServiceProvider).systemNotificationsEnabled,
      isTrue,
    );
    expect(local.permissionRequests, 1);
  });

  testWidgets('About shows the version and the 0000 demo note', (tester) async {
    await pumpAt(tester, Routes.about);
    expect(find.text(S.versionLabel(appVersion)), findsOneWidget);
    await reveal(tester, find.textContaining('0000'));
    expect(find.textContaining('0000'), findsOneWidget);
  });

  group('Refund request', () {
    testWidgets('sends the reason and shows the new status', (tester) async {
      when(
        () => transactions.requestRefund(any(), reason: any(named: 'reason')),
      ).thenAnswer((_) async => refunded(testP2pOut, 'Nhầm người nhận'));
      await pumpAt(tester, Routes.transactionDetail('tx-out'));
      await reveal(tester, find.byKey(const ValueKey('refund-button')));
      await tester.tap(find.byKey(const ValueKey('refund-button')));
      await tester.pumpAndSettle();
      expect(find.text(S.refundSheetNote), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, 'Nhầm người nhận');
      await tester.tap(find.text(S.sendRefundRequest));
      await tester.pumpAndSettle();

      verify(
        () => transactions.requestRefund('tx-out', reason: 'Nhầm người nhận'),
      ).called(1);
      expect(find.text(S.refundRequested), findsOneWidget);
      expect(find.text('Nhầm người nhận'), findsOneWidget);
      expect(find.text(S.refundRequestedAt), findsOneWidget);
      expect(find.byKey(const ValueKey('refund-button')), findsNothing);
    });

    testWidgets('cancelling the sheet sends nothing', (tester) async {
      await pumpAt(tester, Routes.transactionDetail('tx-out'));
      await reveal(tester, find.byKey(const ValueKey('refund-button')));
      await tester.tap(find.byKey(const ValueKey('refund-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.cancel));
      await tester.pumpAndSettle();
      verifyNever(
        () => transactions.requestRefund(any(), reason: any(named: 'reason')),
      );
    });

    testWidgets('409 is shown in Vietnamese', (tester) async {
      when(
        () => transactions.requestRefund(any(), reason: any(named: 'reason')),
      ).thenThrow(
        const ApiException('refund_already_requested', statusCode: 409),
      );
      await pumpAt(tester, Routes.transactionDetail('tx-out'));
      await reveal(tester, find.byKey(const ValueKey('refund-button')));
      await tester.tap(find.byKey(const ValueKey('refund-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.sendRefundRequest));
      await tester.pumpAndSettle();
      expect(
        find.text(
          S.errorMessage(const AppException('refund_already_requested')),
        ),
        findsOneWidget,
      );
    });

    testWidgets('not offered for a top-up (30-day rule: unit test)', (
      tester,
    ) async {
      when(() => transactions.getTransaction(any()))
          .thenAnswer((_) async => testTopup);
      await pumpAt(tester, Routes.transactionDetail('tx-topup'));
      expect(find.byKey(const ValueKey('refund-button')), findsNothing);
    });

    testWidgets('a requested refund shows its time and reason', (tester) async {
      when(() => transactions.getTransaction(any()))
          .thenAnswer((_) async => refunded(testP2pOut, 'Hàng lỗi'));
      await pumpAt(tester, Routes.transactionDetail('tx-out'));
      expect(find.text(S.txStatus('refundRequested')), findsOneWidget);
      expect(find.text('Hàng lỗi'), findsOneWidget);
      expect(find.byKey(const ValueKey('refund-button')), findsNothing);
    });
  });

  group('Phone top-up', () {
    MoneyTransaction topupTx({String status = 'success', String? reason}) =>
        MoneyTransaction(
          id: 'tx-phone',
          code: 'SJ261123PHONE1',
          type: 'phoneTopup',
          title: 'Nạp tiền điện thoại Viettel',
          amount: 50000,
          direction: 'out',
          status: status,
          failureReason: reason,
          createdAt: now,
          source: const TxParty(kind: 'wallet', label: 'Ví'),
          target: const TxParty(
            kind: 'phone',
            id: '0987654321',
            label: 'Viettel 0987654321',
          ),
        );

    testWidgets('own number by default; carrier follows the prefix', (
      tester,
    ) async {
      await pumpAt(tester, Routes.phoneTopup);
      expect(find.text(profile.accountNo), findsOneWidget);
      expect(find.text('${S.carrierLabel}: Vinaphone'), findsOneWidget);
      expect(find.text(S.mockCarrierNote), findsOneWidget);
      expect(find.textContaining('0000'), findsNothing);

      await tester.enterText(field(S.phoneToTopup), '0521234567');
      await tester.pump();
      expect(find.text('${S.carrierLabel}: Vietnamobile'), findsOneWidget);
    });

    testWidgets('unknown prefix and missing face value block the request', (
      tester,
    ) async {
      await pumpAt(tester, Routes.phoneTopup);
      await tester.enterText(field(S.phoneToTopup), '0201234567');
      await tester.pump();
      await reveal(tester, find.text(S.confirm));
      await tester.tap(find.text(S.confirm));
      await tester.pumpAndSettle();
      expect(find.text(S.carrierUnsupported), findsWidgets);
      expect(find.text(S.pickFaceValue), findsOneWidget);
      verifyNever(
        () => topups.topup(
          phone: any(named: 'phone'),
          amount: any(named: 'amount'),
          from: any(named: 'from'),
        ),
      );
    });

    testWidgets('jar without enough money is refused', (tester) async {
      await pumpAt(tester, Routes.phoneTopup);
      await tester.tap(find.widgetWithText(ChoiceChip, '500.000 đ'));
      await tester.pump();
      await reveal(tester, find.text(S.payFrom));
      await tester.tap(find.text(S.wallet).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Du lịch').last); // balance 0
      await tester.pumpAndSettle();
      await reveal(tester, find.text(S.confirm));
      await tester.tap(find.text(S.confirm));
      await tester.pumpAndSettle();
      expect(find.text(S.amountOverBalance), findsOneWidget);
    });

    testWidgets('confirm → POST → result', (tester) async {
      when(
        () => topups.topup(
          phone: any(named: 'phone'),
          amount: any(named: 'amount'),
          from: any(named: 'from'),
        ),
      ).thenAnswer((_) async => topupTx());
      await pumpAt(tester, Routes.phoneTopup);
      await tester.enterText(field(S.phoneToTopup), '0987654321');
      await tester.tap(find.widgetWithText(ChoiceChip, '50.000 đ'));
      await tester.pump();
      await reveal(tester, find.text(S.confirm));
      await tester.tap(find.text(S.confirm));
      await tester.pumpAndSettle();
      expect(
        find.text(
          S.confirmPhoneTopup('50.000 đ', '0987654321', 'Viettel', 'Ví'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, S.confirm).last);
      await tester.pumpAndSettle();
      verify(
        () => topups.topup(
          phone: '0987654321',
          amount: 50000,
          from: const WalletEndpoint(),
        ),
      ).called(1);
      expect(find.text(S.resultSuccess), findsOneWidget);
    });

    testWidgets('carrier refusal shows the failed result with its reason', (
      tester,
    ) async {
      when(
        () => topups.topup(
          phone: any(named: 'phone'),
          amount: any(named: 'amount'),
          from: any(named: 'from'),
        ),
      ).thenAnswer(
        (_) async => topupTx(status: 'failed', reason: 'carrier_rejected'),
      );
      await pumpAt(tester, Routes.phoneTopup);
      await tester.enterText(field(S.phoneToTopup), '0987650000');
      await tester.tap(find.widgetWithText(ChoiceChip, '20.000 đ'));
      await tester.pump();
      await reveal(tester, find.text(S.confirm));
      await tester.tap(find.text(S.confirm));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, S.confirm).last);
      await tester.pumpAndSettle();
      expect(find.text(S.resultFailed), findsOneWidget);
      expect(find.text(S.failureReason('carrier_rejected')), findsOneWidget);
    });
  });

  for (final skin in AppSkin.values) {
    testWidgets('main Phase 6 screens render under ${skin.name}', (
      tester,
    ) async {
      when(() => transactions.getTransaction(any()))
          .thenAnswer((_) async => testReceiptTx);
      for (final location in [
        Routes.settings,
        Routes.accountSettings,
        Routes.notificationSettings,
        Routes.about,
        Routes.phoneTopup,
        Routes.transactionDetail('tx-receipt'),
      ]) {
        await pumpAt(tester, location, skin: skin);
        expect(tester.takeException(), isNull, reason: location);
      }
      // Order block + refund button on the receipt expense.
      await reveal(tester, find.byKey(const ValueKey('refund-button')));
      expect(find.byKey(const ValueKey('order-block')), findsOneWidget);
    });
  }

  group('Notification poller with system notifications off', () {
    test('updates the list but shows nothing', () async {
      await container
          .read(prefsServiceProvider)
          .setSystemNotificationsEnabled(false);
      when(() => notifications.list()).thenAnswer(
        (_) async =>
            NotificationList(unreadCount: 1, items: [testNotification('old')]),
      );
      container.listen(unreadCountProvider, (_, _) {});
      await container.read(notificationsProvider.future);
      container.listen(notificationPollerProvider, (_, _) {});
      final poller = container.read(notificationPollerProvider);
      await poller.pollNow();

      when(() => notifications.list()).thenAnswer(
        (_) async => NotificationList(
          unreadCount: 2,
          items: [testNotification('new'), testNotification('old')],
        ),
      );
      await poller.pollNow();
      expect(local.shown, isEmpty);
      expect(container.read(unreadCountProvider), 2);
    });
  });
}
