/// Suggestions shown under an empty amount field.
const List<int> defaultAmountSuggestions = [50000, 100000, 200000];

/// Smallest amount worth suggesting.
const int minAmountSuggestion = 10000;

/// Upper bound to keep suggestions sane (and far from int overflow).
const int maxAmountSuggestion = 999999999999;

const int _suggestionCount = 3;

/// Quick-pick amounts for the amount field (see SPEC "Ô nhập số tiền").
///
/// - Empty input → 50.000 / 100.000 / 200.000.
/// - Input `n` → the 3 smallest values of n × 10^k (k ≥ 3) that are ≥ 10.000,
///   e.g. "2" → 20.000, 200.000, 2.000.000.
/// - Anything else (zero, letters) → no suggestion.
///
/// Thousands separators (`.`) and spaces typed or shown in the field are ignored.
List<int> suggestAmounts(String input) {
  final digits = input.replaceAll(RegExp(r'[.\s]'), '');
  if (digits.isEmpty) return defaultAmountSuggestions;
  if (!RegExp(r'^\d+$').hasMatch(digits) || digits.length > 12) return const [];

  final n = int.parse(digits);
  if (n <= 0) return const [];

  final result = <int>[];
  var value = n * 1000;
  while (result.length < _suggestionCount && value <= maxAmountSuggestion) {
    if (value >= minAmountSuggestion) result.add(value);
    value *= 10;
  }
  return result;
}
