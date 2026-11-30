// ignore_for_file: deprecated_member_use

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_jars/app/router.dart';
import 'package:smart_jars/app/skins/app_skin.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/core/strings.dart';
import 'package:smart_jars/data/models/account_info.dart';
import 'package:smart_jars/data/models/app_notification.dart';
import 'package:smart_jars/data/models/bank.dart';
import 'package:smart_jars/data/models/money_transaction.dart';
import 'package:smart_jars/data/models/transaction_history.dart';
import 'package:smart_jars/data/models/transfer_request.dart';
import 'package:smart_jars/data/providers.dart';
import 'package:smart_jars/features/auth/providers.dart';
import 'package:smart_jars/features/history/screens/transaction_detail_screen.dart';
import 'package:smart_jars/features/home/screens/home_screen.dart';
import 'package:smart_jars/features/linked_banks/providers.dart';
import 'package:smart_jars/features/notifications/screens/notifications_screen.dart';
import 'package:smart_jars/features/receive/screens/receive_screen.dart';
import 'package:smart_jars/features/search/screens/search_screen.dart';
import 'package:smart_jars/features/transfer/screens/transfer_screen.dart';
import 'package:smart_jars/shared/widgets/result_screen.dart';

import '../helpers/mocks.dart';

class _FakeExporter implements QrExporter {
  int saved = 0;
  int shared = 0;
  String? sharedText;

  @override
  Future<bool> saveToGallery(Uint8List png) async {
    saved++;
    return true;
  }

  @override
  Future<void> share(Uint8List png, String text) async {
    shared++;
    sharedText = text;
  }
}

/// Smoke tests of the Phase 4 screens with mocked repositories.
void main() {
  late MockJarRepository jars;
  late MockLinkedBankRepository linked;
  late MockTransactionRepository transactions;
  late MockTransferRepository transfers;
  late MockNotificationRepository notifications;
  late MockUserRepository users;
  late _FakeExporter exporter;
  late ProviderContainer container;

  const banks = [
    Bank(
      bin: '970436',
      code: 'VCB',
      shortName: 'Vietcombank',
      name: 'Ngoại Thương',
    ),
    Bank(bin: '970418', code: 'BIDV', shortName: 'BIDV', name: 'Đầu tư'),
  ];

  final history = TransactionHistory(
    month: '2026-11',
    totalSpent: 100000,
    previousMonth: '2026-10',
    previousTotalSpent: 0,
    changePercent: null,
    items: [testP2pOut, testP2pIn],
  );

  setUpAll(() {
    registerFallbackValue(const WalletSource());
    registerFallbackValue(const UserTarget('0000000000'));
  });

  setUp(() async {
    jars = MockJarRepository();
    linked = MockLinkedBankRepository();
    transactions = MockTransactionRepository();
    transfers = MockTransferRepository();
    notifications = MockNotificationRepository();
    users = MockUserRepository();
    exporter = _FakeExporter();
    when(() => jars.listJars()).thenAnswer((_) async => testJars);
    when(() => linked.listLinkedBanks())
        .thenAnswer((_) async => [testLinkedBank]);
    when(() => transactions.history()).thenAnswer((_) async => history);
    when(() => transactions.getTransaction(any()))
        .thenAnswer((_) async => testP2pIn);
    when(() => users.getMe())
        .thenAnswer((_) async => testProfile.copyWith(walletBalance: 500000));
    when(() => users.lookupAccount('0987654321')).thenAnswer(
      (_) async =>
          const AccountInfo(accountNo: '0987654321', displayName: 'Trần Thị B'),
    );
    when(() => users.lookupAccount('0900000000'))
        .thenThrow(const ApiException('account_not_found', statusCode: 404));
    when(() => notifications.list()).thenAnswer(
      (_) async => NotificationList(
        unreadCount: 2,
        items: [
          testNotification('n-1', txId: 'tx-in'),
          testNotification('n-2'),
          testNotification('n-3', read: true, title: 'Chuyển tiền thành công'),
        ],
      ),
    );
    SharedPreferences.setMockInitialValues({
      'search.recent': ['Vietcombank', 'du lịch'],
    });
    final prefs = await SharedPreferences.getInstance();
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        jarRepositoryProvider.overrideWithValue(jars),
        linkedBankRepositoryProvider.overrideWithValue(linked),
        transactionRepositoryProvider.overrideWithValue(transactions),
        transferRepositoryProvider.overrideWithValue(transfers),
        notificationRepositoryProvider.overrideWithValue(notifications),
        localNotificationServiceProvider.overrideWithValue(
          FakeLocalNotificationService(),
        ),
        banksProvider.overrideWith((ref) async => banks),
        authRepositoryProvider.overrideWithValue(signedInAuth()),
        userRepositoryProvider.overrideWithValue(users),
        qrExporterProvider.overrideWithValue(exporter),
      ],
    );
    await container.read(sessionProvider.notifier).restore();
  });

  Future<void> pumpAt(WidgetTester tester, String location) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen()),
        GoRoute(
          path: Routes.jars,
          builder: (_, _) => const Scaffold(body: Text('JARS TAB')),
        ),
        GoRoute(
          path: Routes.transfer,
          builder: (_, state) {
            final q = state.uri.queryParameters;
            return TransferScreen(
              initialAccountNo: q['acc'],
              initialBankBin: q['bankBin'],
              toBank: q['to'] == 'bank',
            );
          },
        ),
        GoRoute(path: Routes.receive, builder: (_, _) => const ReceiveScreen()),
        GoRoute(
          path: Routes.notifications,
          builder: (_, _) => const NotificationsScreen(),
        ),
        GoRoute(path: Routes.search, builder: (_, _) => const SearchScreen()),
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
        child: MaterialApp.router(
          theme: AppSkin.classic.theme,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder accountField() =>
      find.widgetWithText(TextFormField, S.recipientAccount);

  group('Home', () {
    testWidgets('bell shows the unread count; buttons open real screens', (
      tester,
    ) async {
      await pumpAt(tester, Routes.home);
      expect(
        find.descendant(of: find.byType(Badge), matching: find.text('2')),
        findsOneWidget,
      );

      await tester.tap(find.text(S.actionReceive));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('receive-qr')), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.notifications_outlined));
      await tester.pumpAndSettle();
      expect(find.text(S.notificationsTitle), findsOneWidget);
    });

    testWidgets('"Chuyển tiền ngân hàng" opens the bank tab', (tester) async {
      await pumpAt(tester, Routes.home);
      await tester.tap(find.text(S.actionBankTransfer));
      await tester.pumpAndSettle();
      expect(find.text(S.receiverAccountNumber), findsOneWidget);
    });
  });

  group('Transfer', () {
    testWidgets('shows the recipient name once 10 digits are typed', (
      tester,
    ) async {
      await pumpAt(tester, Routes.transfer);
      await tester.enterText(accountField(), '098765432');
      await tester.pumpAndSettle();
      verifyNever(() => users.lookupAccount(any()));

      await tester.enterText(accountField(), '0987654321');
      await tester.pumpAndSettle();
      expect(find.text('Trần Thị B'), findsOneWidget);
    });

    testWidgets('unknown and own numbers are reported before confirming', (
      tester,
    ) async {
      await pumpAt(tester, Routes.transfer);
      await tester.enterText(accountField(), '0900000000');
      await tester.pumpAndSettle();
      expect(find.text(S.recipientNotFound), findsOneWidget);

      await tester.enterText(accountField(), testProfile.accountNo);
      await tester.pumpAndSettle();
      expect(find.text(S.recipientIsSelf), findsOneWidget);
      verifyNever(() => users.lookupAccount(testProfile.accountNo));
    });

    testWidgets('source: wallet, savings jars and cards only', (tester) async {
      await pumpAt(tester, Routes.transfer);
      await tester.tap(find.text(S.sourceWallet).first);
      await tester.pumpAndSettle();
      expect(find.text('Du lịch'), findsWidgets); // savings jar
      expect(find.text('Thiết yếu'), findsNothing); // not a savings jar
      expect(find.text('Vietcombank ****6789'), findsWidgets);
    });

    testWidgets('pre-filled from a QR code: confirm, POST and the result', (
      tester,
    ) async {
      when(
        () => transfers.transfer(
          from: any(named: 'from'),
          to: any(named: 'to'),
          amount: any(named: 'amount'),
          note: any(named: 'note'),
        ),
      ).thenAnswer((_) async => testP2pOut);

      await pumpAt(tester, Routes.transferTo(accountNo: '0987654321'));
      expect(find.text('Trần Thị B'), findsOneWidget);
      await tester.tap(find.text('100.000'));
      await tester.enterText(
        find.widgetWithText(TextFormField, S.transferNote),
        'Trả tiền ăn',
      );
      await tester.tap(find.text(S.confirm));
      await tester.pumpAndSettle();
      expect(find.text(S.confirmTransferTitle), findsOneWidget);
      expect(
        find.text(
          '${S.confirmTransferMessage('100.000 đ', 'Ví', 'Trần Thị B (0987654321)')}'
          '\n${S.confirmTransferNote('Trả tiền ăn')}',
        ),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, S.confirm).last);
      await tester.pumpAndSettle();

      verify(
        () => transfers.transfer(
          from: const WalletSource(),
          to: const UserTarget('0987654321'),
          amount: 100000,
          note: 'Trả tiền ăn',
        ),
      ).called(1);
      expect(find.text(S.resultSuccess), findsOneWidget);
    });

    testWidgets('wallet amount above the balance is refused', (tester) async {
      await pumpAt(tester, Routes.transferTo(accountNo: '0987654321'));
      await tester.enterText(
        find.widgetWithText(TextFormField, S.transferAmount),
        '600000',
      );
      await tester.tap(find.text(S.confirm));
      await tester.pumpAndSettle();
      expect(find.text(S.amountOverBalance), findsOneWidget);
      verifyZeroInteractions(transfers);
    });

    testWidgets('to a bank picked from the search (bankBin)', (tester) async {
      when(
        () => transfers.transfer(
          from: any(named: 'from'),
          to: any(named: 'to'),
          amount: any(named: 'amount'),
          note: any(named: 'note'),
        ),
      ).thenAnswer((_) async => testP2pOut);

      await pumpAt(tester, Routes.transferTo(bankBin: '970436'));
      expect(find.text('Vietcombank'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, S.receiverAccountNumber),
        '0123456789',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, S.holderName),
        'Tran Thi B',
      );
      await tester.tap(find.text('50.000'));
      await tester.tap(find.text(S.confirm));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, S.confirm).last);
      await tester.pumpAndSettle();

      verify(
        () => transfers.transfer(
          from: const WalletSource(),
          to: const BankTarget(
            bankBin: '970436',
            bankShortName: 'Vietcombank',
            accountNumber: '0123456789',
            holderName: 'TRAN THI B',
          ),
          amount: 50000,
          note: '',
        ),
      ).called(1);
    });

    testWidgets('server errors are shown in Vietnamese', (tester) async {
      when(
        () => transfers.transfer(
          from: any(named: 'from'),
          to: any(named: 'to'),
          amount: any(named: 'amount'),
          note: any(named: 'note'),
        ),
      ).thenThrow(const ApiException('insufficient_balance', statusCode: 400));

      await pumpAt(tester, Routes.transferTo(accountNo: '0987654321'));
      await tester.tap(find.text('100.000'));
      await tester.tap(find.text(S.confirm));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, S.confirm).last);
      await tester.pumpAndSettle();
      expect(
        find.text(S.errorMessage(const AppException('insufficient_balance'))),
        findsOneWidget,
      );
    });
  });

  group('Receive', () {
    testWidgets('QR, account number, received list; download and share', (
      tester,
    ) async {
      await pumpAt(tester, Routes.receive);
      expect(find.byKey(const ValueKey('receive-qr')), findsOneWidget);
      expect(find.text('${S.accountNo}: 0912345678'), findsOneWidget);
      expect(find.text('Nhận tiền từ Trần Thị B'), findsOneWidget);
      expect(find.text('Chuyển tiền đến Trần Thị B'), findsNothing);

      await tester.runAsync(() async {
        await tester.tap(find.text(S.download));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      expect(exporter.saved, 1);
      expect(find.text(S.qrSaved), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.text(S.share));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      expect(exporter.shared, 1);
      expect(exporter.sharedText, contains('smartjars://pay?acc=0912345678'));
    });
  });

  group('Notifications', () {
    testWidgets('unread highlighted; tap marks read and opens the tx', (
      tester,
    ) async {
      when(() => notifications.markRead('n-1'))
          .thenAnswer((_) async => testNotification('n-1', read: true));

      await pumpAt(tester, Routes.notifications);
      expect(find.byKey(const ValueKey('unread-dot')), findsNWidgets(2));

      await tester.tap(find.text('Nhận tiền').first);
      await tester.pumpAndSettle();
      verify(() => notifications.markRead('n-1')).called(1);
      expect(find.text(S.txDetailTitle), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('unread-dot')), findsOneWidget);
    });

    testWidgets('"Đọc tất cả"', (tester) async {
      when(() => notifications.readAll()).thenAnswer((_) async => 2);
      await pumpAt(tester, Routes.notifications);
      await tester.tap(find.text(S.readAll));
      await tester.pumpAndSettle();
      verify(() => notifications.readAll()).called(1);
      expect(find.byKey(const ValueKey('unread-dot')), findsNothing);
    });
  });

  group('Search', () {
    testWidgets('empty: recent keywords and bank suggestions', (tester) async {
      await pumpAt(tester, Routes.search);
      expect(find.text(S.recentSearches), findsOneWidget);
      expect(find.text('Vietcombank'), findsWidgets);
      expect(find.text('du lịch'), findsOneWidget);
      expect(find.text(S.suggestedBanks), findsOneWidget);
    });

    testWidgets('features, jars and transactions (after the debounce)', (
      tester,
    ) async {
      when(() => transactions.search(any()))
          .thenAnswer((_) async => [testP2pOut]);
      await pumpAt(tester, Routes.search);

      await tester.enterText(find.byType(TextField), 'd');
      await tester.pump();
      expect(find.text(S.searchTypeMore), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'du lich');
      await tester.pump();
      expect(find.text('Du lịch'), findsOneWidget); // jar, no diacritics typed
      verifyNever(() => transactions.search(any()));

      // The search field keeps a blinking cursor: pump explicitly instead of
      // pumpAndSettle.
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      verify(() => transactions.search('du lich')).called(1);
      expect(find.text('Chuyển tiền đến Trần Thị B'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'chuyen tien');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      expect(
        find.widgetWithText(ListTile, S.actionTransfer),
        findsOneWidget,
      ); // feature
    });

    testWidgets('a bank result opens the transfer form to that bank', (
      tester,
    ) async {
      when(() => transactions.search(any())).thenAnswer((_) async => []);
      await pumpAt(tester, Routes.search);
      await tester.enterText(find.byType(TextField), 'bidv');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      await tester.tap(find.widgetWithText(ListTile, 'BIDV'));
      await tester.pumpAndSettle();
      expect(find.text(S.receiverAccountNumber), findsOneWidget);
      expect(find.text('BIDV'), findsOneWidget);
      // The keyword is remembered.
      expect(container.read(prefsServiceProvider).recentSearches.first, 'bidv');
    });
  });
}
