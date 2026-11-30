// ignore_for_file: deprecated_member_use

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
import 'package:smart_jars/data/models/bank.dart';
import 'package:smart_jars/data/models/money_transaction.dart';
import 'package:smart_jars/data/models/transaction_history.dart';
import 'package:smart_jars/data/models/transfer_endpoint.dart';
import 'package:smart_jars/data/providers.dart';
import 'package:smart_jars/features/history/screens/history_screen.dart';
import 'package:smart_jars/features/history/screens/transaction_detail_screen.dart';
import 'package:smart_jars/features/home/screens/home_screen.dart';
import 'package:smart_jars/features/linked_banks/providers.dart';
import 'package:smart_jars/features/linked_banks/screens/link_bank_screen.dart';
import 'package:smart_jars/features/linked_banks/screens/linked_banks_screen.dart';
import 'package:smart_jars/features/topup/screens/topup_withdraw_screen.dart';
import 'package:smart_jars/shared/widgets/result_screen.dart';

import '../helpers/mocks.dart';

/// Smoke tests of the Phase 3 screens with mocked repositories.
void main() {
  late MockJarRepository jars;
  late MockLinkedBankRepository linked;
  late MockBankTransferRepository transfers;
  late MockTransactionRepository transactions;
  late ProviderContainer container;

  const banks = [
    Bank(
      bin: '970436',
      code: 'VCB',
      shortName: 'Vietcombank',
      name: 'Ngoại Thương',
    ),
    Bank(
      bin: '970415',
      code: 'ICB',
      shortName: 'VietinBank',
      name: 'Công thương',
    ),
  ];

  final history = TransactionHistory(
    month: '2026-11',
    totalSpent: 150000,
    previousMonth: '2026-10',
    previousTotalSpent: 200000,
    changePercent: -25,
    items: [testTopup],
  );

  setUpAll(() {
    registerFallbackValue(const WalletEndpoint());
    registerFallbackValue(testBank);
  });

  setUp(() async {
    jars = MockJarRepository();
    linked = MockLinkedBankRepository();
    transfers = MockBankTransferRepository();
    transactions = MockTransactionRepository();
    when(() => jars.listJars()).thenAnswer((_) async => testJars);
    when(() => linked.listLinkedBanks())
        .thenAnswer((_) async => [testLinkedBank]);
    when(() => transactions.history()).thenAnswer((_) async => history);
    when(() => transactions.getTransaction(any()))
        .thenAnswer((_) async => testTopup);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        jarRepositoryProvider.overrideWithValue(jars),
        linkedBankRepositoryProvider.overrideWithValue(linked),
        bankTransferRepositoryProvider.overrideWithValue(transfers),
        transactionRepositoryProvider.overrideWithValue(transactions),
        banksProvider.overrideWith((ref) async => banks),
        authRepositoryProvider.overrideWithValue(signedOutAuth()),
        userRepositoryProvider.overrideWithValue(MockUserRepository()),
      ],
    );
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
          path: Routes.topupWithdraw,
          builder: (_, state) => TopupWithdrawScreen(
            initialTab: state.uri.queryParameters['tab'] == 'withdraw' ? 1 : 0,
          ),
        ),
        GoRoute(
          path: Routes.linkedBanks,
          builder: (_, _) => const LinkedBanksScreen(),
          routes: [
            GoRoute(path: 'new', builder: (_, _) => const LinkBankScreen()),
          ],
        ),
        GoRoute(path: Routes.history, builder: (_, _) => const HistoryScreen()),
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

  testWidgets('Home: Nạp/Rút opens the real screen', (tester) async {
    await pumpAt(tester, Routes.home);
    await tester.tap(find.text(S.actionTopUpWithdraw));
    await tester.pumpAndSettle();
    expect(find.text(S.topupInto), findsOneWidget);
    expect(find.text('Vietcombank ****6789'), findsOneWidget);
  });

  testWidgets('Top-up: confirm sheet, then POST /topups and the result', (
    tester,
  ) async {
    when(
      () => transfers.topup(
        linkedBankId: any(named: 'linkedBankId'),
        to: any(named: 'to'),
        amount: any(named: 'amount'),
        note: any(named: 'note'),
      ),
    ).thenAnswer((_) async => testTopup);

    await pumpAt(tester, Routes.topupWithdraw);
    await tester.tap(find.text('100.000'));
    await tester.tap(find.text(S.confirm));
    await tester.pumpAndSettle();
    expect(find.text(S.confirmTopupTitle), findsOneWidget);
    expect(
      find.text(
        S.confirmTopupMessage('100.000 đ', 'Ví', 'Vietcombank ****6789'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, S.confirm).last);
    await tester.pumpAndSettle();

    verify(
      () => transfers.topup(
        linkedBankId: 'bank-1',
        to: const WalletEndpoint(),
        amount: 100000,
      ),
    ).called(1);
    expect(find.text(S.resultSuccess), findsOneWidget);
  });

  testWidgets('Top-up: cancelling the confirm sheet sends nothing', (
    tester,
  ) async {
    await pumpAt(tester, Routes.topupWithdraw);
    await tester.tap(find.text('100.000'));
    await tester.tap(find.text(S.confirm));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.cancel));
    await tester.pumpAndSettle();
    verifyZeroInteractions(transfers);
  });

  testWidgets('Withdraw: only savings jars; balance is checked', (
    tester,
  ) async {
    await pumpAt(tester, '${Routes.topupWithdraw}?tab=withdraw');
    expect(find.text(S.withdrawFrom), findsOneWidget);

    // Wallet balance is 0 (no session profile).
    await tester.tap(find.text('100.000'));
    await tester.tap(find.text(S.confirm));
    await tester.pumpAndSettle();
    expect(find.text(S.amountOverBalance), findsOneWidget);

    await tester.tap(find.text(S.destSavingsJar));
    await tester.pumpAndSettle();
    // "Du lịch" (savings) is offered, "Thiết yếu" is not.
    expect(find.text('Du lịch'), findsWidgets);
    expect(find.text('Thiết yếu'), findsNothing);
    verifyZeroInteractions(transfers);
  });

  testWidgets('Withdraw error is shown in Vietnamese', (tester) async {
    when(
      () => transfers.withdraw(
        from: any(named: 'from'),
        linkedBankId: any(named: 'linkedBankId'),
        amount: any(named: 'amount'),
        note: any(named: 'note'),
      ),
    ).thenThrow(const ApiException('jar_not_savings', statusCode: 400));
    when(() => jars.listJars())
        .thenAnswer((_) async => [testJars[1].copyWith(balance: 500000)]);

    await pumpAt(tester, '${Routes.topupWithdraw}?tab=withdraw');
    await tester.tap(find.text(S.destSavingsJar));
    await tester.pumpAndSettle();
    await tester.tap(find.text('100.000'));
    await tester.tap(find.text(S.confirm));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, S.confirm).last);
    await tester.pumpAndSettle();

    verify(
      () => transfers.withdraw(
        from: const JarEndpoint('jar-2'),
        linkedBankId: 'bank-1',
        amount: 100000,
      ),
    ).called(1);
    expect(
      find.text(S.errorMessage(const AppException('jar_not_savings'))),
      findsOneWidget,
    );
  });

  testWidgets('Without linked banks the picker offers to link one', (
    tester,
  ) async {
    when(() => linked.listLinkedBanks()).thenAnswer((_) async => []);
    await pumpAt(tester, Routes.topupWithdraw);
    expect(find.text(S.linkBank), findsOneWidget);
    await tester.tap(find.text(S.linkBank));
    await tester.pumpAndSettle();
    expect(find.text(S.linkBankTitle), findsOneWidget);
  });

  testWidgets('Result shows a failed transaction with its reason', (
    tester,
  ) async {
    final failed = MoneyTransaction.fromMap({
      ...testTopup.toMap(),
      'status': 'failed',
      'failureReason': 'bank_limit_exceeded',
    });
    await pumpAt(tester, Routes.home);
    GoRouter.of(tester.element(find.byType(HomeScreen)))
        .push(Routes.result, extra: failed);
    await tester.pumpAndSettle();
    expect(find.text(S.resultFailed), findsOneWidget);
    expect(find.text(S.failureReason('bank_limit_exceeded')), findsOneWidget);
  });

  testWidgets('History: total spent, % vs last month, list → detail', (
    tester,
  ) async {
    await pumpAt(tester, Routes.history);
    expect(find.text(S.monthOverview(11)), findsOneWidget);
    expect(find.text('150.000 đ'), findsOneWidget);
    expect(find.text('25%'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_downward), findsOneWidget);
    expect(find.text('+1.000.000 đ'), findsOneWidget);

    await tester.tap(find.text(testTopup.title));
    await tester.pumpAndSettle();
    expect(find.text(S.txDetailTitle), findsOneWidget);
    expect(find.text('SJ261121TOPUP1'), findsOneWidget);
    expect(find.text(S.txStatus('success')), findsOneWidget);
    expect(find.text('Vietcombank ****6789'), findsWidgets);
    verify(() => transactions.getTransaction('tx-topup')).called(1);
  });

  testWidgets('History: empty month and no previous data', (tester) async {
    when(() => transactions.history()).thenAnswer(
      (_) async => const TransactionHistory(
        month: '2026-11',
        totalSpent: 0,
        previousMonth: '2026-10',
        previousTotalSpent: 0,
        items: [],
      ),
    );
    await pumpAt(tester, Routes.history);
    expect(find.text(S.historyEmpty), findsOneWidget);
    expect(find.text(S.noLastMonthData), findsOneWidget);
  });

  testWidgets('Link bank: search, pick, fill and save', (tester) async {
    when(
      () => linked.linkBank(
        bank: any(named: 'bank'),
        accountNumber: any(named: 'accountNumber'),
        holderName: any(named: 'holderName'),
      ),
    ).thenAnswer((_) async => testLinkedBank);

    await pumpAt(tester, Routes.linkBank);
    await tester.enterText(find.byType(TextField), 'icb');
    await tester.pumpAndSettle();
    expect(find.text('Vietcombank'), findsNothing);
    await tester.tap(find.text('VietinBank'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, S.linkBank));
    await tester.pumpAndSettle();
    expect(find.text(S.accountNumberRequired), findsOneWidget);
    expect(find.text(S.holderNameRequired), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, S.accountNumber),
      '0123456789',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, S.holderName),
      'NGUYEN VAN A',
    );
    await tester.tap(find.widgetWithText(FilledButton, S.linkBank));
    await tester.pumpAndSettle();

    verify(
      () => linked.linkBank(
        bank: banks[1],
        accountNumber: '0123456789',
        holderName: 'NGUYEN VAN A',
      ),
    ).called(1);
  });

  testWidgets('Linked banks: list and unlink after confirmation', (
    tester,
  ) async {
    when(() => linked.unlinkBank(any())).thenAnswer((_) async {});
    await pumpAt(tester, Routes.linkedBanks);
    expect(find.text('Vietcombank ****6789'), findsOneWidget);
    expect(find.text('NGUYEN VAN A'), findsOneWidget);

    when(() => linked.listLinkedBanks()).thenAnswer((_) async => []);
    await tester.tap(find.byTooltip(S.unlinkBank));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, S.unlinkBank));
    await tester.pumpAndSettle();

    verify(() => linked.unlinkBank('bank-1')).called(1);
    expect(find.text(S.linkedBanksEmpty), findsOneWidget);
  });
}
