import 'package:intl/intl.dart';

final NumberFormat _grouping = NumberFormat.decimalPattern('vi_VN');

/// Formats an amount in dong with thousands separators: `1.250.000`.
String formatAmount(int amount) => _grouping.format(amount);

/// Formats money for display: `1.250.000 đ`.
String formatMoney(int amount) => '${formatAmount(amount)} đ';

/// Extracts the digits of a user-typed amount (`1.250.000 đ` → 1250000).
/// Returns null when there are no digits or the value does not fit an int.
int? parseMoney(String input) {
  final digits = input.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return null;
  return int.tryParse(digits);
}
