/// Pure data about how jars look; kept free of Flutter so it can be unit tested.
library;

/// Icon keys understood by the backend (`JAR_ICONS`); widgets map them to icons.
const List<String> jarIconKeys = [
  'essentials',
  'emergency',
  'travel',
  'shopping',
  'education',
  'invest',
  'home',
  'health',
  'gift',
  'car',
  'pet',
  'other',
];

/// Colors offered when creating / editing a jar (`#RRGGBB`, stored on the jar).
/// The first 6 are the colors of the default jars.
const List<String> jarColorPalette = [
  '#2E7D32',
  '#C62828',
  '#0277BD',
  '#AD1457',
  '#6A1B9A',
  '#EF6C00',
  '#00838F',
  '#F9A825',
  '#5D4037',
  '#455A64',
];

/// Expense category codes (backend `EXPENSE_CATEGORIES`); labels in `S.expenseCategory`.
const List<String> expenseCategories = [
  'food',
  'transport',
  'shopping',
  'bills',
  'entertainment',
  'health',
  'education',
  'other',
];

const int _fallbackColor = 0xFF9E9E9E;

/// `#RRGGBB` (or `RRGGBB`) → opaque ARGB int for `Color(...)`.
/// Invalid input gives a neutral grey.
int colorFromHex(String hex) {
  final digits = hex.startsWith('#') ? hex.substring(1) : hex;
  if (!RegExp(r'^[0-9A-Fa-f]{6}$').hasMatch(digits)) return _fallbackColor;
  return 0xFF000000 | int.parse(digits, radix: 16);
}
