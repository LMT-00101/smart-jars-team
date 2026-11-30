import 'money_transaction.dart';

/// Transactions of one month with the spending summary
/// (`GET /transactions?month=YYYY-MM`).
class TransactionHistory {
  const TransactionHistory({
    required this.month,
    required this.totalSpent,
    required this.previousMonth,
    required this.previousTotalSpent,
    required this.items,
    this.changePercent,
  });

  factory TransactionHistory.fromMap(Map<String, dynamic> map) =>
      TransactionHistory(
        month: map['month'] as String? ?? '',
        totalSpent: (map['totalSpent'] as num?)?.toInt() ?? 0,
        previousMonth: map['previousMonth'] as String? ?? '',
        previousTotalSpent: (map['previousTotalSpent'] as num?)?.toInt() ?? 0,
        changePercent: (map['changePercent'] as num?)?.toDouble(),
        items: [
          for (final item in map['items'] as List<dynamic>? ?? const [])
            MoneyTransaction.fromMap(item as Map<String, dynamic>),
        ],
      );

  /// `YYYY-MM` (Vietnam time).
  final String month;

  /// Successful real spending of the month, in dong.
  final int totalSpent;
  final String previousMonth;
  final int previousTotalSpent;

  /// Change vs the previous month in percent (1 decimal); null when the
  /// previous month had no spending.
  final double? changePercent;

  /// Newest first.
  final List<MoneyTransaction> items;

  /// Month number 1–12 of [month] (0 when malformed).
  int get monthNumber =>
      month.length == 7 ? int.tryParse(month.substring(5)) ?? 0 : 0;

  Map<String, dynamic> toMap() => {
    'month': month,
    'totalSpent': totalSpent,
    'previousMonth': previousMonth,
    'previousTotalSpent': previousTotalSpent,
    'changePercent': changePercent,
    'items': [for (final tx in items) tx.toMap()],
  };
}
