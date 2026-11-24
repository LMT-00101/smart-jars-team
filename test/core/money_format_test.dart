import 'package:flutter_test/flutter_test.dart';
import 'package:smart_jars/core/money_format.dart';

void main() {
  group('formatMoney', () {
    test('uses dot grouping and the đ suffix', () {
      expect(formatMoney(1250000), '1.250.000 đ');
      expect(formatMoney(50000), '50.000 đ');
      expect(formatMoney(999), '999 đ');
      expect(formatMoney(0), '0 đ');
    });

    test('handles large and negative amounts', () {
      expect(formatMoney(50000000), '50.000.000 đ');
      expect(formatMoney(-20000), '-20.000 đ');
    });
  });

  group('formatAmount', () {
    test('has no currency suffix', () {
      expect(formatAmount(2000000), '2.000.000');
    });
  });

  group('parseMoney', () {
    test('reads digits from formatted text', () {
      expect(parseMoney('1.250.000 đ'), 1250000);
      expect(parseMoney('50000'), 50000);
      expect(parseMoney(' 20.000 '), 20000);
    });

    test('returns null without digits', () {
      expect(parseMoney(''), isNull);
      expect(parseMoney('đ'), isNull);
    });

    test('round-trips with formatMoney', () {
      for (final v in [0, 1, 10000, 1250000, 50000000]) {
        expect(parseMoney(formatMoney(v)), v);
      }
    });
  });
}
