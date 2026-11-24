import 'package:flutter_test/flutter_test.dart';
import 'package:smart_jars/core/amount_suggest.dart';

void main() {
  group('suggestAmounts', () {
    test('empty input → 50.000 / 100.000 / 200.000', () {
      expect(suggestAmounts(''), [50000, 100000, 200000]);
      expect(suggestAmounts('   '), [50000, 100000, 200000]);
    });

    test('examples from the spec', () {
      expect(suggestAmounts('2'), [20000, 200000, 2000000]);
      expect(suggestAmounts('20'), [20000, 200000, 2000000]);
      expect(suggestAmounts('200'), [200000, 2000000, 20000000]);
    });

    test('values start at 10.000', () {
      expect(suggestAmounts('1'), [10000, 100000, 1000000]);
      expect(suggestAmounts('5'), [50000, 500000, 5000000]);
      expect(suggestAmounts('15'), [15000, 150000, 1500000]);
    });

    test('ignores thousands separators typed in the field', () {
      expect(suggestAmounts('1.500'), [1500000, 15000000, 150000000]);
    });

    test('zero, letters and negatives give no suggestion', () {
      expect(suggestAmounts('0'), isEmpty);
      expect(suggestAmounts('000'), isEmpty);
      expect(suggestAmounts('abc'), isEmpty);
      expect(suggestAmounts('-5'), isEmpty);
      expect(suggestAmounts('2a'), isEmpty);
    });

    test('stops at the upper bound instead of overflowing', () {
      final result = suggestAmounts('500000000');
      expect(result, [500000000000]);
      expect(suggestAmounts('9999999999999'), isEmpty);
      expect(
        suggestAmounts('99999999').every((v) => v <= maxAmountSuggestion),
        isTrue,
      );
    });
  });
}
