/// Income and spending of one month (`GET /stats/monthly`).
class MonthStat {
  const MonthStat({
    required this.month,
    required this.income,
    required this.expense,
  });

  factory MonthStat.fromMap(Map<String, dynamic> map) => MonthStat(
    month: map['month'] as String,
    income: (map['income'] as num?)?.toInt() ?? 0,
    expense: (map['expense'] as num?)?.toInt() ?? 0,
  );

  /// `YYYY-MM`.
  final String month;
  final int income;

  /// "Tổng chi" of the month (same rule as the history screen).
  final int expense;

  int get monthNumber => int.parse(month.substring(5, 7));
  int get year => int.parse(month.substring(0, 4));

  Map<String, dynamic> toMap() => {
    'month': month,
    'income': income,
    'expense': expense,
  };
}

/// The last N months, oldest first (the last one is the current month).
class MonthlyStats {
  const MonthlyStats({required this.months});

  factory MonthlyStats.fromMap(Map<String, dynamic> map) => MonthlyStats(
    months: [
      for (final m in (map['months'] as List<dynamic>? ?? const []))
        MonthStat.fromMap(m as Map<String, dynamic>),
    ],
  );

  final List<MonthStat> months;

  MonthStat? of(String month) {
    for (final m in months) {
      if (m.month == month) return m;
    }
    return null;
  }

  Map<String, dynamic> toMap() => {
    'months': [for (final m in months) m.toMap()],
  };
}

/// Where spent money came from.
enum SpendKind {
  jar,
  wallet,

  /// A linked card / bank account.
  card;

  static SpendKind parse(String? value) => switch (value) {
    'jar' => jar,
    'wallet' => wallet,
    _ => card,
  };
}

/// One source of spending in a month.
class SpendItem {
  const SpendItem({
    required this.kind,
    required this.label,
    required this.amount,
    required this.percent,
    this.id,
    this.color,
    this.icon,
  });

  factory SpendItem.fromMap(Map<String, dynamic> map) => SpendItem(
    kind: SpendKind.parse(map['kind'] as String?),
    id: map['id'] as String?,
    label: map['label'] as String? ?? '',
    color: map['color'] as String?,
    icon: map['icon'] as String?,
    amount: (map['amount'] as num?)?.toInt() ?? 0,
    percent: (map['percent'] as num?)?.toDouble() ?? 0,
  );

  final SpendKind kind;
  final String? id;
  final String label;

  /// `#RRGGBB` of the jar; null for the wallet, cards and deleted jars.
  final String? color;
  final String? icon;
  final int amount;

  /// Share of the month's total, 1 decimal.
  final double percent;
}

/// Spending of a month grouped by source (`GET /stats/by-jar`).
class SpendByJar {
  const SpendByJar({
    required this.month,
    required this.total,
    required this.items,
  });

  factory SpendByJar.fromMap(Map<String, dynamic> map) => SpendByJar(
    month: map['month'] as String,
    total: (map['total'] as num?)?.toInt() ?? 0,
    items: [
      for (final i in (map['items'] as List<dynamic>? ?? const []))
        SpendItem.fromMap(i as Map<String, dynamic>),
    ],
  );

  final String month;

  /// Equals "Tổng chi" of the month.
  final int total;

  /// Biggest first; only sources with spending.
  final List<SpendItem> items;
}
