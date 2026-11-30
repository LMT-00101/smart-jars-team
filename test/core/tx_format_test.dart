import 'package:flutter_test/flutter_test.dart';
import 'package:smart_jars/core/tx_format.dart';

void main() {
  test('signedMoney follows the direction', () {
    expect(signedMoney(1000000, 'in'), '+1.000.000 đ');
    expect(signedMoney(45000, 'out'), '−45.000 đ');
    expect(signedMoney(200000, 'internal'), '200.000 đ');
  });

  test('formatPercent: absolute value, Vietnamese decimal comma', () {
    expect(formatPercent(12.5), '12,5%');
    expect(formatPercent(-25), '25%');
    expect(formatPercent(0), '0%');
    expect(formatPercent(1234.5), '1.234,5%');
  });
}
