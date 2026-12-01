// ignore_for_file: deprecated_member_use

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
import 'package:smart_jars/data/models/app_notification.dart';
import 'package:smart_jars/data/models/plan.dart';
import 'package:smart_jars/data/providers.dart';
import 'package:smart_jars/features/auth/providers.dart';
import 'package:smart_jars/features/jars/screens/jars_screen.dart';
import 'package:smart_jars/features/notifications/screens/notifications_screen.dart';
import 'package:smart_jars/features/plan/screens/distribute_result_screen.dart';
import 'package:smart_jars/features/plan/screens/plan_edit_screen.dart';
import 'package:smart_jars/features/plan/screens/plan_screen.dart';
import 'package:smart_jars/features/plan/widgets/distribute_sheet.dart';
import 'package:smart_jars/shared/widgets/jar_tile.dart';

import '../helpers/mocks.dart';

/// A signed-in session with a known wallet balance.
class _FakeSession extends SessionController {
  _FakeSession(this.wallet);

  final int wallet;

  @override
  SessionState build() =>
      SessionState.signedIn(testProfile.copyWith(walletBalance: wallet));
}

PlanProgress progressOf(PlanProgressItem spending, {int percentTotal = 100}) =>
    PlanProgress(
      month: '2026-11',
      hasPlan: true,
      income: 10000000,
      percentTotal: percentTotal,
      totals: PlanTotals(
        spendingPlanned: spending.planned,
        spendingUsed: spending.used ?? 0,
        spendingRemaining: spending.remaining ?? 0,
      ),
      items: [spending],
    );

PlanProgressItem spendingItem(
  int used,
  PlanStatus status, {
  int planned = 6000000,
}) => PlanProgressItem(
  jarId: 'jar-1',
  jarName: 'Thiết yếu',
  icon: 'essentials',
  color: '#2E7D32',
  isSavings: false,
  percent: 60,
  planned: planned,
  used: used,
  remaining: planned - used,
  usedPercent: used * 1000 ~/ planned / 10,
  status: status,
);

void main() {
  late MockPlanRepository plan;
  late MockJarRepository jars;
  late MockNotificationRepository notifications;
  late ProviderContainer container;
  var wallet = 20000000;

  setUp(() async {
    wallet = 20000000;
    plan = MockPlanRepository();
    jars = MockJarRepository();
    notifications = MockNotificationRepository();
    when(() => plan.progress()).thenAnswer((_) async => testProgress);
    when(() => plan.getPlan()).thenAnswer((_) async => testPlan);
    when(() => jars.listJars()).thenAnswer((_) async => testJars);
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
        planRepositoryProvider.overrideWithValue(plan),
        jarRepositoryProvider.overrideWithValue(jars),
        notificationRepositoryProvider.overrideWithValue(notifications),
        authRepositoryProvider.overrideWithValue(signedOutAuth()),
        userRepositoryProvider.overrideWithValue(MockUserRepository()),
        sessionProvider.overrideWith(() => _FakeSession(wallet)),
      ],
    );
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(path: Routes.jars, builder: (_, _) => const JarsScreen()),
        GoRoute(path: Routes.plan, builder: (_, _) => const PlanScreen()),
        GoRoute(
          path: Routes.planEdit,
          builder: (_, _) => const PlanEditScreen(),
        ),
        GoRoute(
          path: Routes.planResult,
          builder: (_, state) => DistributeResultScreen(
            distribution: state.extra! as Distribution,
          ),
        ),
        GoRoute(
          path: Routes.notifications,
          builder: (_, _) => const NotificationsScreen(),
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

  Color barColor(WidgetTester tester, String key) => tester
      .widget<LinearProgressIndicator>(
        find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(LinearProgressIndicator),
        ),
      )
      .color!;

  group('PlanScreen', () {
    testWidgets('no plan yet: short intro and a "Lập kế hoạch" button', (
      tester,
    ) async {
      when(() => plan.progress()).thenAnswer((_) async => testNoProgress);
      await pumpAt(tester, Routes.plan);

      expect(find.text(S.planIntroTitle), findsOneWidget);
      expect(find.text(S.planIntroBody), findsOneWidget);
      expect(find.byKey(const ValueKey('plan-distribute')), findsNothing);

      when(() => plan.getPlan()).thenAnswer((_) async => testDefaultPlan);
      await tester.tap(find.byKey(const ValueKey('plan-create')));
      await tester.pumpAndSettle();
      expect(find.byType(PlanEditScreen), findsOneWidget);
    });

    testWidgets('with a plan: month, income, totals and every jar', (
      tester,
    ) async {
      await pumpAt(tester, Routes.plan);

      final now = DateTime.now();
      expect(find.text(S.planMonth(now.month, now.year)), findsOneWidget);
      expect(find.text('10.000.000 đ'), findsOneWidget);
      expect(find.text('4.800.000 đ / 6.000.000 đ'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('plan-total-remaining')))
            .data,
        '1.200.000 đ',
      );
      // Spending jar: remaining first, then used / planned (percent).
      expect(find.text(S.planRemaining('1.200.000 đ')), findsOneWidget);
      expect(
        find.text(S.planUsedOf('4.800.000 đ', '6.000.000 đ', '80%')),
        findsOneWidget,
      );
      expect(find.text(S.planStatusWarning), findsOneWidget);
      // Savings jar.
      expect(
        find.text(S.planSavedOf('1.000.000 đ', '4.000.000 đ')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('plan-unassigned')), findsNothing);
    });

    testWidgets('over the plan: "Vượt X" in red and a full bar', (
      tester,
    ) async {
      when(() => plan.progress()).thenAnswer(
        (_) async => progressOf(spendingItem(6100000, PlanStatus.exceeded)),
      );
      await pumpAt(tester, Routes.plan);

      final over = find.text(S.planOver('100.000 đ'));
      expect(over, findsOneWidget);
      final colors = JarsColors.of(tester.element(find.byType(PlanScreen)));
      expect(tester.widget<Text>(over).style?.color, colors.danger);
      expect(find.text(S.planStatusExceeded), findsOneWidget);
      expect(find.text(S.planOverLabel), findsOneWidget);
      final bar = tester.widget<LinearProgressIndicator>(
        find.descendant(
          of: find.byKey(const ValueKey('plan-bar-jar-1')),
          matching: find.byType(LinearProgressIndicator),
        ),
      );
      expect(bar.value, 1.0);
    });

    for (final skin in AppSkin.values) {
      testWidgets('bar colours follow the status (${skin.name})', (
        tester,
      ) async {
        for (final (status, pick, used)
            in <(PlanStatus, Color Function(JarsColors), int)>[
              (PlanStatus.ok, (c) => c.success, 3000000),
              (PlanStatus.warning, (c) => c.warning, 4800000),
              (PlanStatus.exceeded, (c) => c.danger, 6600000),
            ]) {
          when(() => plan.progress())
              .thenAnswer((_) async => progressOf(spendingItem(used, status)));
          await pumpAt(tester, Routes.plan, skin: skin);
          final colors = JarsColors.of(tester.element(find.byType(PlanScreen)));
          expect(barColor(tester, 'plan-bar-jar-1'), pick(colors));
        }
      });
    }

    testWidgets('savings jars get a neutral bar and no warning text', (
      tester,
    ) async {
      await pumpAt(tester, Routes.plan);
      final primary = Theme.of(tester.element(find.byType(PlanScreen)))
          .colorScheme
          .primary;
      expect(barColor(tester, 'plan-bar-jar-2'), primary);
      final colors = JarsColors.of(tester.element(find.byType(PlanScreen)));
      expect(barColor(tester, 'plan-bar-jar-2'), isNot(colors.danger));
      expect(barColor(tester, 'plan-bar-jar-2'), isNot(colors.warning));
    });

    testWidgets(
      'a deleted jar leaves "Còn X% chưa chia" and blocks distributing',
      (tester) async {
        when(() => plan.progress()).thenAnswer(
          (_) async =>
              progressOf(spendingItem(0, PlanStatus.ok), percentTotal: 90),
        );
        await pumpAt(tester, Routes.plan);
        expect(find.text(S.planUnassigned(10)), findsOneWidget);
        final button = tester.widget<FilledButton>(
          find
                  .descendant(
                    of: find.byKey(const ValueKey('plan-distribute')),
                    matching: find.byType(FilledButton),
                  )
                  .evaluate()
                  .isEmpty
              ? find.byKey(const ValueKey('plan-distribute'))
              : find.descendant(
                  of: find.byKey(const ValueKey('plan-distribute')),
                  matching: find.byType(FilledButton),
                ),
        );
        expect(button.onPressed, isNull);
      },
    );

    testWidgets('error state with a retry button', (tester) async {
      when(() => plan.progress()).thenThrow(const NetworkException());
      await pumpAt(tester, Routes.plan);
      expect(find.textContaining('kết nối mạng'), findsOneWidget);

      when(() => plan.progress()).thenAnswer((_) async => testProgress);
      await tester.tap(find.text(S.retry));
      await tester.pumpAndSettle();
      expect(find.text(S.planSpendingSection), findsOneWidget);
    });

    testWidgets('"Sửa kế hoạch" opens the editor', (tester) async {
      await pumpAt(tester, Routes.plan);
      await tester.tap(find.byKey(const ValueKey('plan-edit')));
      await tester.pumpAndSettle();
      expect(find.byType(PlanEditScreen), findsOneWidget);
    });
  });

  group('PlanEditScreen', () {
    FilledButton saveButton(WidgetTester tester) => tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, S.planSave),
    );

    Future<void> enterIncome(WidgetTester tester, String digits) async {
      await tester.enterText(find.byType(TextFormField).first, digits);
      await tester.pump();
    }

    testWidgets(
      'save is locked until the percents total 100 and income is set',
      (tester) async {
        when(() => plan.getPlan()).thenAnswer((_) async => testDefaultPlan);
        await pumpAt(tester, Routes.planEdit);

        // 55 + 10 = 65: not 100, no income.
        expect(find.text(S.planAssigned(65)), findsOneWidget);
        expect(saveButton(tester).onPressed, isNull);

        await enterIncome(tester, '10000000');
        expect(saveButton(tester).onPressed, isNull); // still 65%

        await tester.enterText(
          find.byKey(const ValueKey('plan-percent-jar-2')),
          '45',
        );
        await tester.pump();
        expect(find.text(S.planAssigned(100)), findsOneWidget);
        expect(saveButton(tester).onPressed, isNotNull);

        // Back to 101: locked again, with the reason.
        await tester.tap(find.byKey(const ValueKey('plan-inc-jar-2')));
        await tester.pump();
        expect(find.text(S.planAssigned(101)), findsOneWidget);
        expect(find.text(S.planPercentMustBe100), findsOneWidget);
        expect(saveButton(tester).onPressed, isNull);
      },
    );

    testWidgets('without income the save stays locked even at 100%', (
      tester,
    ) async {
      when(() => plan.getPlan()).thenAnswer(
        (_) async => const Plan(
          exists: false,
          percentTotal: 100,
          items: [
            PlanItem(
              jarId: 'jar-1',
              jarName: 'Thiết yếu',
              icon: 'essentials',
              color: '#2E7D32',
              isSavings: false,
              percent: 100,
            ),
          ],
        ),
      );
      await pumpAt(tester, Routes.planEdit);
      expect(find.text(S.planAssigned(100)), findsOneWidget);
      expect(saveButton(tester).onPressed, isNull);
      await enterIncome(tester, '1000000');
      expect(saveButton(tester).onPressed, isNotNull);
    });

    testWidgets('the "Đã chia N%" bar is green at 100 and red otherwise', (
      tester,
    ) async {
      await pumpAt(tester, Routes.planEdit); // testPlan totals 100
      final colors = JarsColors.of(tester.element(find.byType(PlanEditScreen)));
      LinearProgressIndicator bar() => tester.widget<LinearProgressIndicator>(
        find.byKey(const ValueKey('plan-assigned-bar')),
      );
      expect(bar().color, colors.success);
      await tester.tap(find.byKey(const ValueKey('plan-dec-jar-1')));
      await tester.pump();
      expect(find.text(S.planAssigned(99)), findsOneWidget);
      expect(bar().color, colors.danger);
      expect(find.text(S.planUnassigned(1)), findsOneWidget);
    });

    testWidgets(
      'amounts appear next to the percents (leftover to the largest)',
      (tester) async {
        await pumpAt(tester, Routes.planEdit);
        await enterIncome(tester, '10000001');
        // 60% / 40% of 10.000.001 → floors 6.000.000 + 4.000.000, +1 to the 60%.
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('plan-amount-jar-1')))
              .data,
          '6.000.001 đ',
        );
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('plan-amount-jar-2')))
              .data,
          '4.000.000 đ',
        );
      },
    );

    testWidgets(
      'percent field shows "55" and "100" in full on a 360 dp screen',
      (tester) async {
        await pumpAt(tester, Routes.planEdit);
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 3; // 360 dp wide
        await tester.pumpAndSettle();

        Future<void> expectFits(String id, String text) async {
          final key = ValueKey('plan-percent-$id');
          await tester.enterText(find.byKey(key), text);
          await tester.pump();
          final field = tester.widget<TextField>(find.byKey(key));
          expect(field.controller!.text, text);
          expect(
            tester.getSize(find.byKey(key)).width,
            greaterThanOrEqualTo(64),
          );
          final editable = find.descendant(
            of: find.byKey(key),
            matching: find.byType(EditableText),
          );
          final style = tester.widget<EditableText>(editable).style;
          final painter = TextPainter(
            text: TextSpan(text: text, style: style),
            textDirection: TextDirection.ltr,
          )..layout();
          // The visible area of the text is at least as wide as the text.
          expect(
            tester.renderObject<RenderBox>(editable).size.width,
            greaterThanOrEqualTo(painter.width),
          );
          painter.dispose();
        }

        await expectFits('jar-1', '55');
        await expectFits('jar-2', '100');
        // The "%" sits outside the field, and nothing overflowed.
        expect(find.text(S.planPercentHint), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'percent field refuses more than 3 digits and values above 100',
      (tester) async {
        await pumpAt(tester, Routes.planEdit);
        final key = const ValueKey('plan-percent-jar-1');
        await tester.enterText(find.byKey(key), '150');
        await tester.pump();
        expect(
          tester.widget<TextField>(find.byKey(key)).controller!.text,
          isNot('150'),
        );
        await tester.enterText(find.byKey(key), '1000');
        await tester.pump();
        expect(
          tester.widget<TextField>(find.byKey(key)).controller!.text,
          isNot('1000'),
        );
      },
    );

    testWidgets('+ / − change the percent and stop at 0 and 100', (
      tester,
    ) async {
      await pumpAt(tester, Routes.planEdit);
      await tester.tap(find.byKey(const ValueKey('plan-dec-jar-1')));
      await tester.pump();
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('plan-percent-jar-1')))
            .controller!
            .text,
        '59',
      );
      await tester.enterText(
        find.byKey(const ValueKey('plan-percent-jar-1')),
        '0',
      );
      await tester.pump();
      expect(
        tester
            .widget<IconButton>(find.byKey(const ValueKey('plan-dec-jar-1')))
            .onPressed,
        isNull,
      );
    });

    testWidgets('"Dùng tỷ lệ 6 hũ" fills the 55/10/10/10/10/5 defaults', (
      tester,
    ) async {
      await pumpAt(tester, Routes.planEdit);
      await tester.tap(find.byKey(const ValueKey('plan-use-defaults')));
      await tester.pump();
      String pct(String id) => tester
          .widget<TextField>(find.byKey(ValueKey('plan-percent-$id')))
          .controller!
          .text;
      expect(pct('jar-1'), '55'); // Thiết yếu
      expect(pct('jar-2'), '10'); // Du lịch
      expect(find.text(S.planAssigned(65)), findsOneWidget);
    });

    testWidgets('saves income and percents', (tester) async {
      when(
        () => plan.savePlan(
          income: any(named: 'income'),
          percents: any(named: 'percents'),
        ),
      ).thenAnswer((_) async => testPlan);
      await pumpAt(tester, Routes.planEdit);
      await tester.tap(find.widgetWithText(FilledButton, S.planSave));
      await tester.pumpAndSettle();
      verify(
        () => plan.savePlan(
          income: 10000000,
          percents: {'jar-1': 60, 'jar-2': 40},
        ),
      ).called(1);
    });

    testWidgets('a server error is shown and the form stays', (tester) async {
      when(
        () => plan.savePlan(
          income: any(named: 'income'),
          percents: any(named: 'percents'),
        ),
      ).thenThrow(const ApiException('plan_percent_not_100', statusCode: 400));
      await pumpAt(tester, Routes.planEdit);
      await tester.tap(find.widgetWithText(FilledButton, S.planSave));
      await tester.pumpAndSettle();
      expect(find.byType(PlanEditScreen), findsOneWidget);
      expect(find.textContaining('100%'), findsWidgets);
    });

    testWidgets('load failure shows the error with a retry', (tester) async {
      when(() => plan.getPlan()).thenThrow(const NetworkException());
      await pumpAt(tester, Routes.planEdit);
      expect(find.textContaining('kết nối mạng'), findsOneWidget);
    });
  });

  group('Distribute sheet', () {
    Future<void> openSheet(WidgetTester tester) async {
      await pumpAt(tester, Routes.plan);
      await tester.tap(find.byKey(const ValueKey('plan-distribute')));
      await tester.pumpAndSettle();
    }

    FilledButton confirmButton(WidgetTester tester) =>
        tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, S.distributeConfirm),
        );

    testWidgets(
      'pre-fills the income, shows the wallet and a correct preview',
      (tester) async {
        await openSheet(tester);
        expect(
          find.descendant(
            of: find.byType(DistributeSheet),
            matching: find.text(S.distributeTitle),
          ),
          findsOneWidget,
        );
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('distribute-wallet')))
              .data,
          '20.000.000 đ',
        );
        expect(find.text('10.000.000'), findsOneWidget); // the amount field
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey('distribute-share-jar-1')),
              )
              .data,
          '6.000.000 đ',
        );
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey('distribute-share-jar-2')),
              )
              .data,
          '4.000.000 đ',
        );
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('distribute-total')))
              .data,
          '10.000.000 đ',
        );
        expect(confirmButton(tester).onPressed, isNotNull);
      },
    );

    testWidgets('10.000.001 đ: the leftover dong goes to the largest percent', (
      tester,
    ) async {
      await openSheet(tester);
      await tester.enterText(find.byType(TextFormField).last, '10000001');
      await tester.pump();
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('distribute-share-jar-1')))
            .data,
        '6.000.001 đ',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('distribute-share-jar-2')))
            .data,
        '4.000.000 đ',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('distribute-total')))
            .data,
        '10.000.001 đ',
      );
    });

    testWidgets('more than the wallet holds is refused', (tester) async {
      wallet = 5000000;
      await openSheet(tester);
      expect(find.byKey(const ValueKey('distribute-over')), findsOneWidget);
      expect(confirmButton(tester).onPressed, isNull);
    });

    testWidgets('confirm calls distribute and opens the result screen', (
      tester,
    ) async {
      when(() => plan.distribute(10000000)).thenAnswer(
        (_) async => const Distribution(
          amount: 10000000,
          items: [
            DistributionItem(
              jarId: 'jar-1',
              jarName: 'Thiết yếu',
              amount: 6000000,
            ),
            DistributionItem(
              jarId: 'jar-2',
              jarName: 'Du lịch',
              amount: 4000000,
            ),
          ],
        ),
      );
      await openSheet(tester);
      await tester.tap(find.widgetWithText(FilledButton, S.distributeConfirm));
      await tester.pumpAndSettle();

      verify(() => plan.distribute(10000000)).called(1);
      expect(find.byType(DistributeResultScreen), findsOneWidget);
      expect(find.text(S.distributeDone), findsOneWidget);
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('distribute-result-amount')),
            )
            .data,
        '10.000.000 đ',
      );
      expect(find.text('6.000.000 đ'), findsOneWidget);
      expect(find.text('4.000.000 đ'), findsOneWidget);
    });

    testWidgets('a server error is shown in the sheet and nothing opens', (
      tester,
    ) async {
      when(
        () => plan.distribute(any()),
      ).thenThrow(const ApiException('insufficient_balance', statusCode: 400));
      await openSheet(tester);
      await tester.tap(find.widgetWithText(FilledButton, S.distributeConfirm));
      await tester.pumpAndSettle();
      expect(find.text('Số dư không đủ.'), findsOneWidget);
      expect(find.byType(DistributeResultScreen), findsNothing);
    });
  });

  group('JarsScreen', () {
    testWidgets('jar tiles show the balance only: no percent, no bar', (
      tester,
    ) async {
      await pumpAt(tester, Routes.jars);
      expect(find.byType(JarTile), findsNWidgets(2));
      expect(
        find.descendant(
          of: find.byType(JarTile),
          matching: find.textContaining('%'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(JarTile),
          matching: find.byType(LinearProgressIndicator),
        ),
        findsNothing,
      );
      expect(find.text('300.000 đ'), findsWidgets);
    });

    testWidgets('the "Kế hoạch tháng" button opens the plan screen', (
      tester,
    ) async {
      await pumpAt(tester, Routes.jars);
      await tester.ensureVisible(find.byKey(const ValueKey('open-plan')));
      await tester.tap(find.byKey(const ValueKey('open-plan')));
      await tester.pumpAndSettle();
      expect(find.byType(PlanScreen), findsOneWidget);
    });
  });

  group('Notifications', () {
    testWidgets('budget alerts show up like other notifications', (
      tester,
    ) async {
      when(() => notifications.list(limit: any(named: 'limit'))).thenAnswer(
        (_) async => NotificationList(
          unreadCount: 2,
          items: [
            testNotification(
              'n1',
              title: 'Hũ Thiết yếu sắp hết kế hoạch chi',
              type: 'budgetWarning',
            ),
            testNotification(
              'n2',
              title: 'Hũ Thiết yếu đã vượt kế hoạch',
              type: 'budgetExceeded',
            ),
            testNotification('n3', title: 'Nhận tiền'),
          ],
        ),
      );
      await pumpAt(tester, Routes.notifications);
      expect(find.text('Hũ Thiết yếu sắp hết kế hoạch chi'), findsOneWidget);
      expect(find.text('Hũ Thiết yếu đã vượt kế hoạch'), findsOneWidget);
      expect(find.byIcon(Icons.warning_amber_rounded), findsNWidgets(2));
      expect(find.byIcon(Icons.notifications_active), findsOneWidget);
    });
  });
}
