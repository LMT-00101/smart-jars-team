import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_jars/data/models/stats.dart';
import 'package:smart_jars/data/repositories/stats_repository.dart';

import '../helpers/mocks.dart';

void main() {
  late MockApiClient api;
  late ApiStatsRepository repo;

  setUp(() {
    api = MockApiClient();
    repo = ApiStatsRepository(api);
  });

  test(
    'monthly calls GET /stats/monthly?months=N and parses the months',
    () async {
      when(() => api.get('/stats/monthly?months=3')).thenAnswer(
        (_) async => {
          'months': [
            {'month': '2026-09', 'income': 0, 'expense': 100000},
            {'month': '2026-10', 'income': 1000000, 'expense': 0},
            {'month': '2026-11', 'income': 5300000, 'expense': 1300000},
          ],
        },
      );
      final stats = await repo.monthly(months: 3);
      expect(stats.months, hasLength(3));
      expect(stats.months.last.month, '2026-11');
      expect(stats.months.last.monthNumber, 11);
      expect(stats.months.last.year, 2026);
      expect(stats.months.last.income, 5300000);
      expect(stats.months.last.expense, 1300000);
      expect(stats.of('2026-10')!.income, 1000000);
      expect(stats.of('2020-01'), isNull);
    },
  );

  test('monthly defaults to 6 months', () async {
    when(() => api.get('/stats/monthly?months=6'))
        .thenAnswer((_) async => {'months': []});
    expect((await repo.monthly()).months, isEmpty);
  });

  test(
    'byJar passes the month and parses kinds, colours and percents',
    () async {
      when(() => api.get('/stats/by-jar?month=2026-11')).thenAnswer(
        (_) async => {
          'month': '2026-11',
          'total': 1300000,
          'items': [
            {
              'kind': 'jar',
              'id': 'j1',
              'label': 'Thiết yếu',
              'color': '#2E7D32',
              'icon': 'essentials',
              'amount': 550000,
              'percent': 42.3,
            },
            {
              'kind': 'wallet',
              'id': null,
              'label': 'Ví',
              'color': null,
              'icon': null,
              'amount': 400000,
              'percent': 30,
            },
            {'kind': 'card', 'label': 'x', 'amount': 100000, 'percent': 7.7},
          ],
        },
      );
      final data = await repo.byJar(month: '2026-11');
      expect(data.total, 1300000);
      expect(data.items.map((i) => i.kind), [
        SpendKind.jar,
        SpendKind.wallet,
        SpendKind.card,
      ]);
      expect(data.items.first.color, '#2E7D32');
      expect(data.items[1].color, isNull);
      expect(data.items[1].percent, 30.0);
    },
  );

  test('byJar without a month sends no query', () async {
    when(() => api.get('/stats/by-jar'))
        .thenAnswer((_) async => {'month': '2026-11', 'total': 0, 'items': []});
    expect((await repo.byJar()).items, isEmpty);
  });
}
