import 'package:intl/intl.dart';

import 'money_format.dart';

/// `+1.000 đ` for money coming in (`direction` `in`), `−1.000 đ` going out
/// (`out`), no sign for internal moves (jar transfers).
String signedMoney(int amount, String direction) {
  final sign = switch (direction) {
    'in' => '+',
    'out' => '−',
    _ => '',
  };
  return '$sign${formatMoney(amount)}';
}

final NumberFormat _percent = NumberFormat('#,##0.#', 'vi_VN');

/// Absolute value as a Vietnamese percentage: `12.5` → `12,5%`, `-25` → `25%`.
String formatPercent(double value) => '${_percent.format(value.abs())}%';
