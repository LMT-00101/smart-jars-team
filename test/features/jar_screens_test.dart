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
import 'package:smart_jars/data/models/money_transaction.dart';
import 'package:smart_jars/data/models/transfer_endpoint.dart';
import 'package:smart_jars/data/providers.dart';
import 'package:smart_jars/features/expenses/screens/expense_screen.dart';
import 'package:smart_jars/features/home/screens/home_screen.dart';
import 'package:smart_jars/features/jars/screens/jar_transfer_screen.dart';
import 'package:smart_jars/features/jars/screens/jars_screen.dart';
import 'package:smart_jars/shared/widgets/result_screen.dart';

import '../helpers/mocks.dart';

/// Smoke tests: the Phase 2 screens build with data and wire the repository.
void main() {
  late MockJarRepository jars;
  late ProviderContainer container;

  setUpAll(() {
    registerFallbackValue(const WalletEndpoint());
  });

  setUp(() async {
    jars = MockJarRepository();
    when(() => jars.listJars()).thenAnswer((_) async => testJars);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        jarRepositoryProvider.overrideWithValue(jars),
        authRepositoryProvider.overrideWithValue(signedOutAuth()),
        userRepositoryProvider.overrideWithValue(MockUserRepository()),
      ],
    );
  });

  Future<void> pumpAt(WidgetTester tester, String location) async {
    // A tall phone screen so whole forms are visible.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen()),
        GoRoute(path: Routes.jars, builder: (_, _) => const JarsScreen()),
        GoRoute(
          path: Routes.jarTransfer,
          builder: (_, _) => const JarTransferScreen(),
        ),
        GoRoute(path: Routes.expense, builder: (_, _) => const ExpenseScreen()),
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

  testWidgets('Home shows the quick actions; coming-soon items say so', (
    tester,
  ) async {
    await pumpAt(tester, Routes.home);
    expect(find.text(S.actionJarTransfer), findsOneWidget);
    // Section title + the "Chuyển tiền" quick action (Phase 4).
    expect(find.text(S.transferSection), findsNWidgets(2));
    await tester.tap(find.text(S.actionGroupFund));
    await tester.pump();
    expect(find.text(S.comingSoon), findsOneWidget);
  });

  testWidgets('Jars screen lists jars with the chart', (tester) async {
    await pumpAt(tester, Routes.jars);
    expect(find.text('Thiết yếu'), findsWidgets);
    expect(find.text('Du lịch'), findsOneWidget);
    expect(find.text('300.000 đ'), findsWidgets);
    expect(find.text('Thiết yếu 100.0%'), findsOneWidget);
  });

  testWidgets('Jar transfer checks the balance; same jar clears the target', (
    tester,
  ) async {
    when(
      () => jars.transfer(
        from: any(named: 'from'),
        to: any(named: 'to'),
        amount: any(named: 'amount'),
        note: any(named: 'note'),
      ),
    ).thenAnswer((_) async => testTransaction);

    await pumpAt(tester, Routes.jarTransfer);
    // Wallet balance is 0 (no session profile), so 100.000 is too much.
    await tester.tap(find.text('100.000'));
    await tester.tap(find.text(S.confirmJarTransfer));
    await tester.pump();
    expect(find.text(S.amountOverBalance), findsOneWidget);

    // From the jar with money instead.
    await tester.tap(find.text(S.wallet).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thiết yếu').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.confirmJarTransfer));
    await tester.pumpAndSettle();

    // Target "Thiết yếu" was cleared when it became the source.
    expect(find.text(S.pickTarget), findsWidgets);
    verifyNever(
      () => jars.transfer(
        from: any(named: 'from'),
        to: any(named: 'to'),
        amount: any(named: 'amount'),
        note: any(named: 'note'),
      ),
    );
  });

  testWidgets('Jar transfer error is shown in Vietnamese', (tester) async {
    when(
      () => jars.transfer(
        from: any(named: 'from'),
        to: any(named: 'to'),
        amount: any(named: 'amount'),
        note: any(named: 'note'),
      ),
    ).thenThrow(const ApiException('same_source_target', statusCode: 400));

    await pumpAt(tester, Routes.jarTransfer);
    // Jar "Thiết yếu" (300.000) → wallet.
    await tester.tap(find.text(S.wallet).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thiết yếu').last);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byType(DropdownButtonFormField<TransferEndpoint>).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.wallet).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('50.000'));
    await tester.tap(find.text(S.confirmJarTransfer));
    await tester.pumpAndSettle();

    expect(find.text('Nguồn và đích phải khác nhau.'), findsOneWidget);
    verify(
      () => jars.transfer(
        from: const JarEndpoint('jar-1'),
        to: const WalletEndpoint(),
        amount: 50000,
        note: '',
      ),
    ).called(1);
  });

  testWidgets('Expense records from the jar with money and shows result', (
    tester,
  ) async {
    final expenses = MockExpenseRepository();
    container.dispose();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        jarRepositoryProvider.overrideWithValue(jars),
        expenseRepositoryProvider.overrideWithValue(expenses),
        authRepositoryProvider.overrideWithValue(signedOutAuth()),
        userRepositoryProvider.overrideWithValue(MockUserRepository()),
      ],
    );
    when(
      () => expenses.recordExpense(
        jarId: any(named: 'jarId'),
        amount: any(named: 'amount'),
        category: any(named: 'category'),
        note: any(named: 'note'),
        spentAt: any(named: 'spentAt'),
      ),
    ).thenAnswer((_) async => testTransaction);

    await pumpAt(tester, Routes.expense);
    await tester.tap(find.text('50.000'));
    await tester.tap(find.text(S.expenseCategory('transport')));
    await tester.tap(find.text(S.saveExpense));
    await tester.pumpAndSettle();

    verify(
      () => expenses.recordExpense(
        jarId: 'jar-1',
        amount: 50000,
        category: 'transport',
        note: '',
        spentAt: null,
      ),
    ).called(1);
    expect(find.text(S.resultSuccess), findsOneWidget);
    expect(find.text('SJ261121ABC123'), findsOneWidget);
  });
}
