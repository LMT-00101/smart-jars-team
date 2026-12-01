// ignore_for_file: deprecated_member_use

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_jars/app/router.dart';
import 'package:smart_jars/app/skins/app_skin.dart';
import 'package:smart_jars/app/skins/jars_colors.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/core/strings.dart';
import 'package:smart_jars/data/models/stats.dart';
import 'package:smart_jars/data/providers.dart';
import 'package:smart_jars/features/auth/providers.dart';
import 'package:smart_jars/features/history/screens/history_screen.dart';
import 'package:smart_jars/features/home/screens/home_screen.dart';
import 'package:smart_jars/features/stats/screens/stats_screen.dart';
import 'package:smart_jars/data/models/transaction_history.dart';

import '../helpers/mocks.dart';

const _monthly = MonthlyStats(
  months: [
    MonthStat(month: '2026-06', income: 0, expense: 0),
    MonthStat(month: '2026-07', income: 2000000, expense: 500000),
    MonthStat(month: '2026-08', income: 0, expense: 0),
    MonthStat(month: '2026-09', income: 1000000, expense: 100000),
    MonthStat(month: '2026-10', income: 3000000, expense: 3300000),
    MonthStat(month: '2026-11', income: 5300000, expense: 1300000),
  ],
);

const _november = SpendByJar(
  month: '2026-11',
  total: 1300000,
  items: [
    SpendItem(
      kind: SpendKind.jar,
      id: 'j1',
      label: 'Thiết yếu',
      color: '#2E7D32',
      amount: 550000,
      percent: 42.3,
    ),
    SpendItem(
      kind: SpendKind.wallet,
      label: 'Ví',
      amount: 400000,
      percent: 30.8,
    ),
    SpendItem(
      kind: SpendKind.jar,
      id: 'j2',
      label: 'Mua sắm',
      color: '#C62828',
      amount: 250000,
      percent: 19.2,
    ),
    SpendItem(
      kind: SpendKind.card,
      label: 'Vietcombank',
      amount: 100000,
      percent: 7.7,
    ),
    SpendItem(
      kind: SpendKind.jar,
      id: 'j3',
      label: 'Học tập',
      color: '#0277BD',
      amount: 0,
      percent: 0,
    ),
  ],
);

const _october = SpendByJar(
  month: '2026-10',
  total: 3300000,
  items: [
    SpendItem(
      kind: SpendKind.jar,
      id: 'j2',
      label: 'Mua sắm',
      color: '#C62828',
      amount: 3300000,
      percent: 100,
    ),
  ],
);

void main() {
  late MockStatsRepository stats;
  late MockTransactionRepository transactions;
  late ProviderContainer container;

  setUp(() {
    stats = MockStatsRepository();
    transactions = MockTransactionRepository();
    when(() => stats.monthly(months: 6)).thenAnswer((_) async => _monthly);
    when(() => stats.byJar(month: '2026-11'))
        .thenAnswer((_) async => _november);
    when(() => stats.byJar(month: '2026-10')).thenAnswer((_) async => _october);
    when(() => stats.byJar(month: '2026-09')).thenAnswer(
      (_) async => const SpendByJar(month: '2026-09', total: 0, items: []),
    );
    when(() => transactions.history()).thenAnswer(
      (_) async => const TransactionHistory(
        month: '2026-11',
        totalSpent: 1300000,
        previousMonth: '2026-10',
        previousTotalSpent: 0,
        changePercent: null,
        items: [],
      ),
    );
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpAt(
    WidgetTester tester,
    String location, {
    AppSkin skin = AppSkin.classic,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final prefs = await SharedPreferences.getInstance();
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        statsRepositoryProvider.overrideWithValue(stats),
        transactionRepositoryProvider.overrideWithValue(transactions),
        authRepositoryProvider.overrideWithValue(signedOutAuth()),
        userRepositoryProvider.overrideWithValue(MockUserRepository()),
        sessionProvider.overrideWith(() => _FakeSession()),
      ],
    );
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen()),
        GoRoute(path: Routes.history, builder: (_, _) => const HistoryScreen()),
        GoRoute(path: Routes.stats, builder: (_, _) => const StatsScreen()),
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

  String textOf(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(ValueKey(key))).data!;

  group('StatsScreen', () {
    testWidgets('shows the current month, its income / spending and the bars', (
      tester,
    ) async {
      await pumpAt(tester, Routes.stats);

      expect(textOf(tester, 'stats-month'), S.monthLabel(11, 2026));
      expect(textOf(tester, 'stats-income'), '5.300.000 đ');
      expect(textOf(tester, 'stats-expense'), '1.300.000 đ');
      final chart = tester.widget<BarChart>(
        find.byKey(const ValueKey('stats-monthly-chart')),
      );
      expect(chart.data.barGroups, hasLength(6));
      expect(chart.data.barGroups.last.barRods.map((r) => r.toY), [
        5300000,
        1300000,
      ]);
    });

    testWidgets('spend by jar: grey wallet / card, jar colours, 0 đ hidden', (
      tester,
    ) async {
      await pumpAt(tester, Routes.stats);
      final colors = JarsColors.of(tester.element(find.byType(StatsScreen)));

      Color barOf(String key) =>
          tester.widget<Container>(find.byKey(ValueKey(key))).color!;
      expect(barOf('spend-bar-j1'), const Color(0xFF2E7D32));
      expect(barOf('spend-bar-j2'), const Color(0xFFC62828));
      expect(barOf('spend-bar-wallet'), colors.mutedText);
      expect(barOf('spend-bar-card'), colors.mutedText);
      expect(find.byKey(const ValueKey('spend-j3')), findsNothing);
      expect(find.text(S.statsLinkedCards), findsOneWidget);
      expect(find.text('550.000 đ · 42.3%'), findsOneWidget);
      // The wallet shows as "Ví", not the server label.
      expect(find.text(S.wallet), findsOneWidget);
    });

    testWidgets('previous / next month switch the month and the by-jar data', (
      tester,
    ) async {
      await pumpAt(tester, Routes.stats);
      await tester.tap(find.byTooltip(S.previousMonth));
      await tester.pumpAndSettle();

      expect(textOf(tester, 'stats-month'), S.monthLabel(10, 2026));
      expect(textOf(tester, 'stats-expense'), '3.300.000 đ');
      expect(find.byKey(const ValueKey('spend-j2')), findsOneWidget);
      expect(find.byKey(const ValueKey('spend-j1')), findsNothing);
      // Next is available again, and disabled on the current month.
      await tester.tap(find.byTooltip(S.nextMonth));
      await tester.pumpAndSettle();
      expect(textOf(tester, 'stats-month'), S.monthLabel(11, 2026));
      expect(
        tester
            .widget<IconButton>(
              find.widgetWithIcon(IconButton, Icons.chevron_right),
            )
            .onPressed,
        isNull,
      );
    });

    testWidgets('tapping a month on the chart selects it', (tester) async {
      await pumpAt(tester, Routes.stats);
      final chart = tester.widget<BarChart>(
        find.byKey(const ValueKey('stats-monthly-chart')),
      );
      // Simulate a tap on the October group (index 4).
      chart.data.barTouchData.touchCallback!(
        FlTapUpEvent(TapUpDetails(kind: PointerDeviceKind.touch)),
        BarTouchResponse(
          touchLocation: Offset.zero,
          touchChartCoordinate: Offset.zero,
          spot: BarTouchedSpot(
            BarChartGroupData(x: 4),
            4,
            BarChartRodData(toY: 0),
            0,
            null,
            -1,
            const FlSpot(4, 0),
            Offset.zero,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(textOf(tester, 'stats-month'), S.monthLabel(10, 2026));
    });

    testWidgets('a month without spending shows the empty state', (
      tester,
    ) async {
      await pumpAt(tester, Routes.stats);
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byTooltip(S.previousMonth));
        await tester.pumpAndSettle();
      }
      expect(textOf(tester, 'stats-month'), S.monthLabel(9, 2026));
      expect(find.byKey(const ValueKey('stats-empty')), findsOneWidget);
    });

    testWidgets('error shows the message and "Thử lại" reloads', (
      tester,
    ) async {
      var fail = true;
      when(() => stats.monthly(months: 6)).thenAnswer((_) async {
        if (fail) throw const NetworkException();
        return _monthly;
      });
      await pumpAt(tester, Routes.stats);
      expect(find.text(S.retry), findsOneWidget);
      fail = false;
      await tester.tap(find.text(S.retry));
      await tester.pumpAndSettle();
      expect(textOf(tester, 'stats-month'), S.monthLabel(11, 2026));
    });

    testWidgets('loading shows a spinner', (tester) async {
      when(() => stats.monthly(months: 6)).thenAnswer(
        (_) => Future.delayed(const Duration(seconds: 5), () => _monthly),
      );
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [statsRepositoryProvider.overrideWithValue(stats)],
          child: MaterialApp(
            theme: AppSkin.classic.theme,
            home: const StatsScreen(),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
    });

    for (final skin in [AppSkin.classic, AppSkin.midnight]) {
      testWidgets('renders under ${skin.name}', (tester) async {
        await pumpAt(tester, Routes.stats, skin: skin);
        expect(
          find.byKey(const ValueKey('stats-monthly-chart')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Home month summary card', () {
    testWidgets('shows month, income, spending, percent and top spender', (
      tester,
    ) async {
      await pumpAt(tester, Routes.home);

      expect(find.text(S.homeMonth(11)), findsOneWidget);
      expect(textOf(tester, 'month-income'), '5.300.000 đ');
      expect(textOf(tester, 'month-expense'), '1.300.000 đ');
      // 1.300.000 / 5.300.000 = 24,5% → 25%
      expect(textOf(tester, 'month-percent'), S.spentOfIncome(25));
      expect(textOf(tester, 'month-top'), S.topSpender('Thiết yếu'));
    });

    testWidgets('the percent bar is hidden when the income is 0', (
      tester,
    ) async {
      when(() => stats.monthly(months: 6)).thenAnswer(
        (_) async => const MonthlyStats(
          months: [MonthStat(month: '2026-11', income: 0, expense: 80000)],
        ),
      );
      await pumpAt(tester, Routes.home);
      expect(find.byKey(const ValueKey('month-expense')), findsOneWidget);
      expect(find.byKey(const ValueKey('month-percent')), findsNothing);
      expect(find.byKey(const ValueKey('month-percent-bar')), findsNothing);
    });

    testWidgets('no top spender line when nothing was spent', (tester) async {
      when(() => stats.byJar(month: '2026-11')).thenAnswer(
        (_) async => const SpendByJar(month: '2026-11', total: 0, items: []),
      );
      await pumpAt(tester, Routes.home);
      expect(find.byKey(const ValueKey('month-top')), findsNothing);
      expect(find.byKey(const ValueKey('month-percent')), findsOneWidget);
    });

    testWidgets('the wallet can be the top spender, shown as "Ví"', (
      tester,
    ) async {
      when(() => stats.byJar(month: '2026-11')).thenAnswer(
        (_) async => const SpendByJar(
          month: '2026-11',
          total: 10,
          items: [
            SpendItem(
              kind: SpendKind.wallet,
              label: 'Ví',
              amount: 10,
              percent: 100,
            ),
          ],
        ),
      );
      await pumpAt(tester, Routes.home);
      expect(textOf(tester, 'month-top'), S.topSpender(S.wallet));
    });

    testWidgets('tapping the card opens the statistics screen', (tester) async {
      await pumpAt(tester, Routes.home);
      await tester.tap(find.byKey(const ValueKey('month-summary')));
      await tester.pumpAndSettle();
      expect(find.byType(StatsScreen), findsOneWidget);
    });

    testWidgets('hidden when the statistics cannot be loaded', (tester) async {
      when(() => stats.monthly(months: 6)).thenThrow(const NetworkException());
      await pumpAt(tester, Routes.home);
      expect(find.byKey(const ValueKey('month-summary')), findsNothing);
    });
  });

  group('History screen', () {
    testWidgets('keeps a Thống kê button that opens the statistics', (
      tester,
    ) async {
      await pumpAt(tester, Routes.history);
      await tester.tap(find.byKey(const ValueKey('open-stats')));
      await tester.pumpAndSettle();
      expect(find.byType(StatsScreen), findsOneWidget);
    });
  });
}

class _FakeSession extends SessionController {
  @override
  SessionState build() => SessionState.signedIn(testProfile);
}
