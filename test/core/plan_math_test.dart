import 'package:flutter_test/flutter_test.dart';
import 'package:smart_jars/core/plan_math.dart';

/// Same cases as `backend/test/plan.test.ts`: the preview must match the server.
void main() {
  List<PlanJar> jars(List<String> names) => [
    for (var i = 0; i < names.length; i++)
      PlanJar(id: names[i], name: names[i], order: i),
  ];
  final six = jars(defaultJarNames);
  final sixPercents = {
    for (var i = 0; i < 6; i++) defaultJarNames[i]: defaultPlanPercents[i],
  };

  test('the 6-jar method totals 100', () {
    expect(defaultPlanPercents.fold(0, (a, b) => a + b), 100);
    expect(defaultPlanPercents, [55, 10, 10, 10, 10, 5]);
  });

  group('expectedAmounts', () {
    test('10.000.000 đ → 5.500.000 / 1.000.000 ×4 / 500.000', () {
      final a = expectedAmounts(10000000, six, sixPercents);
      expect(a['Thiết yếu'], 5500000);
      expect(a['Khẩn cấp'], 1000000);
      expect(a['Đầu tư'], 500000);
    });

    test('10.000.001 đ: the extra dong goes to the largest percent', () {
      final a = expectedAmounts(10000001, six, sixPercents);
      expect(a['Thiết yếu'], 5500001);
      expect(a['Khẩn cấp'], 1000000);
      expect(a['Đầu tư'], 500000);
      expect(a.values.fold(0, (x, y) => x + y), 10000001);
    });

    test('always adds up to the income when the percents total 100', () {
      for (final income in [1, 7, 99, 101, 999999999999, 1000000000000]) {
        final sum = expectedAmounts(
          income,
          six,
          sixPercents,
        ).values.fold(0, (x, y) => x + y);
        expect(sum, income);
      }
    });

    test('a tie on the largest percent goes to the lower order', () {
      final a = expectedAmounts(101, jars(['A', 'B']), {'A': 50, 'B': 50});
      expect([a['A'], a['B']], [51, 50]);
    });

    test('10 đ by 33/33/34 → 3, 3, 4', () {
      final a = expectedAmounts(10, jars(['A', 'B', 'C']), {
        'A': 33,
        'B': 33,
        'C': 34,
      });
      expect([a['A'], a['B'], a['C']], [3, 3, 4]);
    });

    test('0% jars are left out; a total other than 100 gets no leftover', () {
      final a = expectedAmounts(1001, jars(['A', 'B']), {'A': 90, 'B': 0});
      expect(a.containsKey('B'), isFalse);
      expect(a['A'], 900);
    });
  });

  group('defaultPercents', () {
    test('matches the default jars by name', () {
      final p = defaultPercents(six);
      expect([for (final j in six) p[j.id]], [55, 10, 10, 10, 10, 5]);
    });

    test('a renamed default jar keeps its slot; a user-made jar is 0', () {
      final p = defaultPercents(const [
        PlanJar(id: 'a', name: 'Ăn uống', order: 0),
        PlanJar(id: 'b', name: 'Khẩn cấp', order: 1),
        PlanJar(id: 'c', name: 'Sở thích', order: 6),
      ]);
      expect(p['a'], 55);
      expect(p['b'], 10);
      expect(p['c'], 0);
    });

    test('name matching ignores case', () {
      final p = defaultPercents(const [
        PlanJar(id: 'a', name: 'THIẾT YẾU', order: 3),
      ]);
      expect(p['a'], 55);
    });
  });
}
