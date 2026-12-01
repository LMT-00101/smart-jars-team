import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/core/strings.dart';
import 'package:smart_jars/data/models/app_notification.dart';
import 'package:smart_jars/data/models/plan.dart';
import 'package:smart_jars/data/repositories/plan_repository.dart';

import '../helpers/mocks.dart';

void main() {
  late MockApiClient api;
  late ApiPlanRepository repo;

  final planJson = {
    'exists': true,
    'income': 10000000,
    'percentTotal': 100,
    'items': [
      {
        'jarId': 'jar-1',
        'jarName': 'Thiết yếu',
        'icon': 'essentials',
        'color': '#2E7D32',
        'isSavings': false,
        'percent': 60,
        'amount': 6000000,
      },
      {
        'jarId': 'jar-2',
        'jarName': 'Du lịch',
        'icon': 'travel',
        'color': '#0277BD',
        'isSavings': true,
        'percent': 40,
        'amount': 4000000,
      },
    ],
  };

  setUp(() {
    api = MockApiClient();
    repo = ApiPlanRepository(api);
  });

  group('models', () {
    test('Plan.fromMap', () {
      final p = Plan.fromMap(planJson);
      expect(p, testPlan);
      expect(p.items.last.isSavings, isTrue);
    });

    test('a default plan has no income and no amounts', () {
      final p = Plan.fromMap({
        'exists': false,
        'income': null,
        'percentTotal': 100,
        'items': [
          {
            'jarId': 'j',
            'jarName': 'Thiết yếu',
            'icon': 'essentials',
            'color': '#2E7D32',
            'isSavings': false,
            'percent': 55,
            'amount': null,
          },
        ],
      });
      expect(p.exists, isFalse);
      expect(p.income, isNull);
      expect(p.items.single.amount, isNull);
    });

    test('PlanItem toMap round-trips', () {
      final item = testPlan.items.first;
      expect(PlanItem.fromMap(item.toMap()), item);
    });

    test('PlanProgress.fromMap: spending, savings, totals, unassigned', () {
      final p = PlanProgress.fromMap({
        'month': '2026-11',
        'hasPlan': true,
        'income': 10000000,
        'percentTotal': 90,
        'totals': {
          'spendingPlanned': 6000000,
          'spendingUsed': 6100000,
          'spendingRemaining': -100000,
          'savingsPlanned': 3000000,
          'savingsSaved': 500000,
        },
        'items': [
          {
            'jarId': 'jar-1',
            'jarName': 'Thiết yếu',
            'icon': 'essentials',
            'color': '#2E7D32',
            'kind': 'spending',
            'percent': 60,
            'planned': 6000000,
            'used': 6100000,
            'remaining': -100000,
            'usedPercent': 101.7,
            'saved': null,
            'savedPercent': null,
            'status': 'exceeded',
          },
          {
            'jarId': 'jar-2',
            'jarName': 'Du lịch',
            'icon': 'travel',
            'color': '#0277BD',
            'kind': 'savings',
            'percent': 30,
            'planned': 3000000,
            'used': null,
            'remaining': null,
            'usedPercent': null,
            'saved': 500000,
            'savedPercent': 16.7,
            'status': 'none',
          },
        ],
      });
      expect(p.spending.single.isOver, isTrue);
      expect(p.spending.single.status, PlanStatus.exceeded);
      expect(p.savings.single.saved, 500000);
      expect(p.savings.single.status, PlanStatus.none);
      expect(p.totals.spendingRemaining, -100000);
      expect(p.unassigned, 10);
    });

    test('no plan: hasPlan false, nothing unassigned', () {
      final p = PlanProgress.fromMap({
        'month': '2026-11',
        'hasPlan': false,
        'income': null,
        'percentTotal': 0,
        'totals': null,
        'items': [],
      });
      expect(p.hasPlan, isFalse);
      expect(p.unassigned, 0);
      expect(p.totals, const PlanTotals());
    });

    test('PlanStatus.parse', () {
      expect(PlanStatus.parse('ok'), PlanStatus.ok);
      expect(PlanStatus.parse('warning'), PlanStatus.warning);
      expect(PlanStatus.parse('exceeded'), PlanStatus.exceeded);
      expect(PlanStatus.parse('none'), PlanStatus.none);
      expect(PlanStatus.parse(null), PlanStatus.none);
    });

    test('Distribution.fromMap', () {
      final d = Distribution.fromMap({
        'amount': 1000,
        'items': [
          {'jarId': 'jar-1', 'jarName': 'Thiết yếu', 'amount': 600},
          {'jarId': 'jar-2', 'jarName': 'Du lịch', 'amount': 400},
        ],
        'transactions': [testTransaction.toMap()],
      });
      expect(d.amount, 1000);
      expect(d.items.map((i) => i.amount), [600, 400]);
      expect(d.transactions.single.id, testTransaction.id);
    });
  });

  group('AppNotification type', () {
    test('defaults to transaction (older notifications)', () {
      final n = AppNotification.fromMap({'id': 'n1', 'title': 't'});
      expect(n.type, 'transaction');
      expect(n.isBudgetAlert, isFalse);
    });

    test('budget alerts are recognised and survive toMap/copyWith', () {
      for (final type in ['budgetWarning', 'budgetExceeded']) {
        final n = AppNotification.fromMap({'id': 'n1', 'type': type});
        expect(n.isBudgetAlert, isTrue);
        expect(n.copyWith(read: true).type, type);
        expect(AppNotification.fromMap(n.toMap()), n);
      }
    });
  });

  group('repository', () {
    test('getPlan calls GET /plan', () async {
      when(() => api.get('/plan')).thenAnswer((_) async => planJson);
      expect(await repo.getPlan(), testPlan);
    });

    test('savePlan calls PUT /plan with income and percents', () async {
      when(() => api.put('/plan', body: any(named: 'body')))
          .thenAnswer((_) async => planJson);
      await repo.savePlan(
        income: 10000000,
        percents: {'jar-1': 60, 'jar-2': 40},
      );
      verify(
        () => api.put(
          '/plan',
          body: {
            'income': 10000000,
            'percents': {'jar-1': 60, 'jar-2': 40},
          },
        ),
      ).called(1);
    });

    test('progress calls GET /plan/progress', () async {
      when(() => api.get('/plan/progress')).thenAnswer(
        (_) async => {
          'month': '2026-11',
          'hasPlan': false,
          'income': null,
          'percentTotal': 0,
          'totals': null,
          'items': [],
        },
      );
      expect((await repo.progress()).hasPlan, isFalse);
    });

    test('distribute calls POST /plan/distribute with the amount', () async {
      when(() => api.post('/plan/distribute', body: any(named: 'body')))
          .thenAnswer(
            (_) async => {
              'amount': 1000,
              'items': [
                {'jarId': 'jar-1', 'jarName': 'Thiết yếu', 'amount': 1000},
              ],
              'transactions': [],
            },
          );
      final d = await repo.distribute(1000);
      expect(d.items.single.amount, 1000);
      verify(() => api.post('/plan/distribute', body: {'amount': 1000}))
          .called(1);
    });

    test('API errors are passed on and translated', () {
      when(
        () => api.put('/plan', body: any(named: 'body')),
      ).thenThrow(const ApiException('plan_percent_not_100', statusCode: 400));
      expect(
        repo.savePlan(income: 1, percents: {'a': 99}),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            'plan_percent_not_100',
          ),
        ),
      );
      expect(
        S.errorMessage(
          const ApiException('plan_percent_not_100', statusCode: 400),
        ),
        contains('100%'),
      );
      expect(
        S.errorMessage(const ApiException('plan_not_found', statusCode: 404)),
        contains('kế hoạch'),
      );
    });
  });
}
