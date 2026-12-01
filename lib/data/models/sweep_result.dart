import 'money_transaction.dart';

/// How much one jar gave to the wallet in a sweep.
class SweepItem {
  const SweepItem({
    required this.jarId,
    required this.jarName,
    required this.amount,
  });

  factory SweepItem.fromMap(Map<String, dynamic> map) => SweepItem(
    jarId: map['jarId'] as String,
    jarName: map['jarName'] as String? ?? '',
    amount: (map['amount'] as num?)?.toInt() ?? 0,
  );

  final String jarId;
  final String jarName;
  final int amount;
}

/// Result of `POST /jars/sweep`: jars emptied into the wallet.
class SweepResult {
  const SweepResult({
    required this.total,
    required this.items,
    this.transactions = const [],
  });

  factory SweepResult.fromMap(Map<String, dynamic> map) => SweepResult(
    total: (map['total'] as num?)?.toInt() ?? 0,
    items: [
      for (final i in map['items'] as List<dynamic>? ?? const [])
        SweepItem.fromMap(i as Map<String, dynamic>),
    ],
    transactions: [
      for (final t in map['transactions'] as List<dynamic>? ?? const [])
        MoneyTransaction.fromMap(t as Map<String, dynamic>),
    ],
  );

  /// Money added to the wallet.
  final int total;

  /// Only jars that had money.
  final List<SweepItem> items;
  final List<MoneyTransaction> transactions;
}
