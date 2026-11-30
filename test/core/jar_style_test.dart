import 'package:flutter_test/flutter_test.dart';
import 'package:smart_jars/core/jar_style.dart';
import 'package:smart_jars/core/strings.dart';

void main() {
  test('colorFromHex parses #RRGGBB as opaque ARGB', () {
    expect(colorFromHex('#2E7D32'), 0xFF2E7D32);
    expect(colorFromHex('0277bd'), 0xFF0277BD);
  });

  test('colorFromHex falls back to grey for invalid input', () {
    expect(colorFromHex(''), 0xFF9E9E9E);
    expect(colorFromHex('#12345'), 0xFF9E9E9E);
    expect(colorFromHex('red'), 0xFF9E9E9E);
  });

  test('icon keys match the backend list; palette is valid hex', () {
    expect(jarIconKeys, hasLength(12));
    expect(jarIconKeys.take(6), [
      'essentials',
      'emergency',
      'travel',
      'shopping',
      'education',
      'invest',
    ]);
    for (final hex in jarColorPalette) {
      expect(hex, matches(RegExp(r'^#[0-9A-F]{6}$')));
    }
  });

  test('every expense category has a distinct Vietnamese label', () {
    final labels = expenseCategories.map(S.expenseCategory).toSet();
    expect(labels, hasLength(expenseCategories.length));
    expect(S.expenseCategory('food'), 'Ăn uống');
    expect(S.expenseCategory('other'), 'Khác');
  });
}
