/// Vietnamese mobile carriers by number prefix and the phone top-up amounts.
/// Same table as `backend/src/services/carriers.ts` (the server checks again).
library;

const Map<String, List<String>> carrierPrefixes = {
  'Viettel': [
    '086', '096', '097', '098', '032', '033', '034', '035', '036', '037', //
    '038', '039',
  ],
  'Vinaphone': ['088', '091', '094', '081', '082', '083', '084', '085'],
  'MobiFone': ['089', '090', '093', '070', '076', '077', '078', '079'],
  'Vietnamobile': ['092', '052', '056', '058'],
  'Gmobile': ['099', '059'],
};

/// Allowed top-up amounts in dong.
const List<int> topupAmounts = [10000, 20000, 50000, 100000, 200000, 500000];

/// Carrier of [phone] from its first 3 digits, or null when unknown (or
/// fewer than 3 digits typed).
String? carrierOf(String phone) {
  if (phone.length < 3) return null;
  final prefix = phone.substring(0, 3);
  for (final entry in carrierPrefixes.entries) {
    if (entry.value.contains(prefix)) return entry.key;
  }
  return null;
}
