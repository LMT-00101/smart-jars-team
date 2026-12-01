import 'money_transaction.dart';

/// Usage state of a spending jar against its planned amount.
enum PlanStatus {
  /// Savings jars (never warned).
  none,

  /// Below 80% of the plan.
  ok,

  /// 80% or more.
  warning,

  /// 100% or more.
  exceeded;

  static PlanStatus parse(String? value) => switch (value) {
    'ok' => ok,
    'warning' => warning,
    'exceeded' => exceeded,
    _ => none,
  };
}

/// One jar's share of the monthly plan (`GET|PUT /plan`).
class PlanItem {
  const PlanItem({
    required this.jarId,
    required this.jarName,
    required this.icon,
    required this.color,
    required this.isSavings,
    required this.percent,
    this.amount,
  });

  factory PlanItem.fromMap(Map<String, dynamic> map) => PlanItem(
    jarId: map['jarId'] as String,
    jarName: map['jarName'] as String? ?? '',
    icon: map['icon'] as String? ?? 'other',
    color: map['color'] as String? ?? '#9E9E9E',
    isSavings: map['isSavings'] as bool? ?? false,
    percent: (map['percent'] as num?)?.toInt() ?? 0,
    amount: (map['amount'] as num?)?.toInt(),
  );

  final String jarId;
  final String jarName;
  final String icon;
  final String color;
  final bool isSavings;

  /// Whole percent 0–100.
  final int percent;

  /// Planned dong per month; null while no plan has been saved.
  final int? amount;

  Map<String, dynamic> toMap() => {
    'jarId': jarId,
    'jarName': jarName,
    'icon': icon,
    'color': color,
    'isSavings': isSavings,
    'percent': percent,
    'amount': amount,
  };

  @override
  bool operator ==(Object other) =>
      other is PlanItem &&
      other.jarId == jarId &&
      other.jarName == jarName &&
      other.icon == icon &&
      other.color == color &&
      other.isSavings == isSavings &&
      other.percent == percent &&
      other.amount == amount;

  @override
  int get hashCode =>
      Object.hash(jarId, jarName, icon, color, isSavings, percent, amount);
}

/// The monthly plan: expected income and a percent per jar (total 100).
class Plan {
  const Plan({
    required this.exists,
    required this.percentTotal,
    required this.items,
    this.income,
  });

  factory Plan.fromMap(Map<String, dynamic> map) => Plan(
    exists: map['exists'] as bool? ?? false,
    income: (map['income'] as num?)?.toInt(),
    percentTotal: (map['percentTotal'] as num?)?.toInt() ?? 0,
    items: [
      for (final item in map['items'] as List<dynamic>? ?? const [])
        PlanItem.fromMap(item as Map<String, dynamic>),
    ],
  );

  /// False: the percents are the server's defaults and nothing was saved.
  final bool exists;
  final int? income;

  /// Total of the percents of the jars that exist (below 100 after a jar was
  /// deleted).
  final int percentTotal;
  final List<PlanItem> items;

  @override
  bool operator ==(Object other) =>
      other is Plan &&
      other.exists == exists &&
      other.income == income &&
      other.percentTotal == percentTotal &&
      _listEquals(other.items, items);

  @override
  int get hashCode =>
      Object.hash(exists, income, percentTotal, Object.hashAll(items));
}

/// A jar in the progress view (only jars with a percent above 0).
class PlanProgressItem {
  const PlanProgressItem({
    required this.jarId,
    required this.jarName,
    required this.icon,
    required this.color,
    required this.isSavings,
    required this.percent,
    required this.planned,
    this.used,
    this.remaining,
    this.usedPercent,
    this.saved,
    this.savedPercent,
    this.status = PlanStatus.none,
  });

  factory PlanProgressItem.fromMap(Map<String, dynamic> map) =>
      PlanProgressItem(
        jarId: map['jarId'] as String,
        jarName: map['jarName'] as String? ?? '',
        icon: map['icon'] as String? ?? 'other',
        color: map['color'] as String? ?? '#9E9E9E',
        isSavings: map['kind'] == 'savings',
        percent: (map['percent'] as num?)?.toInt() ?? 0,
        planned: (map['planned'] as num?)?.toInt() ?? 0,
        used: (map['used'] as num?)?.toInt(),
        remaining: (map['remaining'] as num?)?.toInt(),
        usedPercent: (map['usedPercent'] as num?)?.toDouble(),
        saved: (map['saved'] as num?)?.toInt(),
        savedPercent: (map['savedPercent'] as num?)?.toDouble(),
        status: PlanStatus.parse(map['status'] as String?),
      );

  final String jarId;
  final String jarName;
  final String icon;
  final String color;
  final bool isSavings;
  final int percent;
  final int planned;

  /// Spending jars: spent this month.
  final int? used;

  /// Spending jars: planned − used (negative = over the plan).
  final int? remaining;
  final double? usedPercent;

  /// Savings jars: money that came into the jar this month.
  final int? saved;
  final double? savedPercent;
  final PlanStatus status;

  bool get isOver => (remaining ?? 0) < 0;

  @override
  bool operator ==(Object other) =>
      other is PlanProgressItem &&
      other.jarId == jarId &&
      other.jarName == jarName &&
      other.icon == icon &&
      other.color == color &&
      other.isSavings == isSavings &&
      other.percent == percent &&
      other.planned == planned &&
      other.used == used &&
      other.remaining == remaining &&
      other.usedPercent == usedPercent &&
      other.saved == saved &&
      other.savedPercent == savedPercent &&
      other.status == status;

  @override
  int get hashCode => Object.hash(
    jarId,
    jarName,
    icon,
    color,
    isSavings,
    percent,
    planned,
    used,
    remaining,
    usedPercent,
    saved,
    savedPercent,
    status,
  );
}

/// Month totals of the plan.
class PlanTotals {
  const PlanTotals({
    this.spendingPlanned = 0,
    this.spendingUsed = 0,
    this.spendingRemaining = 0,
    this.savingsPlanned = 0,
    this.savingsSaved = 0,
  });

  factory PlanTotals.fromMap(Map<String, dynamic>? map) => PlanTotals(
    spendingPlanned: (map?['spendingPlanned'] as num?)?.toInt() ?? 0,
    spendingUsed: (map?['spendingUsed'] as num?)?.toInt() ?? 0,
    spendingRemaining: (map?['spendingRemaining'] as num?)?.toInt() ?? 0,
    savingsPlanned: (map?['savingsPlanned'] as num?)?.toInt() ?? 0,
    savingsSaved: (map?['savingsSaved'] as num?)?.toInt() ?? 0,
  );

  final int spendingPlanned;
  final int spendingUsed;
  final int spendingRemaining;
  final int savingsPlanned;
  final int savingsSaved;

  @override
  bool operator ==(Object other) =>
      other is PlanTotals &&
      other.spendingPlanned == spendingPlanned &&
      other.spendingUsed == spendingUsed &&
      other.spendingRemaining == spendingRemaining &&
      other.savingsPlanned == savingsPlanned &&
      other.savingsSaved == savingsSaved;

  @override
  int get hashCode => Object.hash(
    spendingPlanned,
    spendingUsed,
    spendingRemaining,
    savingsPlanned,
    savingsSaved,
  );
}

/// Plan vs. reality for a month (`GET /plan/progress`).
class PlanProgress {
  const PlanProgress({
    required this.month,
    required this.hasPlan,
    required this.percentTotal,
    required this.totals,
    required this.items,
    this.income,
  });

  factory PlanProgress.fromMap(Map<String, dynamic> map) => PlanProgress(
    month: map['month'] as String? ?? '',
    hasPlan: map['hasPlan'] as bool? ?? false,
    income: (map['income'] as num?)?.toInt(),
    percentTotal: (map['percentTotal'] as num?)?.toInt() ?? 0,
    totals: PlanTotals.fromMap(map['totals'] as Map<String, dynamic>?),
    items: [
      for (final item in map['items'] as List<dynamic>? ?? const [])
        PlanProgressItem.fromMap(item as Map<String, dynamic>),
    ],
  );

  final String month;
  final bool hasPlan;
  final int? income;
  final int percentTotal;
  final PlanTotals totals;
  final List<PlanProgressItem> items;

  List<PlanProgressItem> get spending => [
    for (final i in items)
      if (!i.isSavings) i,
  ];

  List<PlanProgressItem> get savings => [
    for (final i in items)
      if (i.isSavings) i,
  ];

  /// Percent of the plan not handed out yet (jars were deleted).
  int get unassigned => hasPlan && percentTotal < 100 ? 100 - percentTotal : 0;

  @override
  bool operator ==(Object other) =>
      other is PlanProgress &&
      other.month == month &&
      other.hasPlan == hasPlan &&
      other.income == income &&
      other.percentTotal == percentTotal &&
      other.totals == totals &&
      _listEquals(other.items, items);

  @override
  int get hashCode => Object.hash(
    month,
    hasPlan,
    income,
    percentTotal,
    totals,
    Object.hashAll(items),
  );
}

/// What one jar received from a distribution.
class DistributionItem {
  const DistributionItem({
    required this.jarId,
    required this.jarName,
    required this.amount,
  });

  factory DistributionItem.fromMap(Map<String, dynamic> map) =>
      DistributionItem(
        jarId: map['jarId'] as String,
        jarName: map['jarName'] as String? ?? '',
        amount: (map['amount'] as num?)?.toInt() ?? 0,
      );

  final String jarId;
  final String jarName;
  final int amount;

  @override
  bool operator ==(Object other) =>
      other is DistributionItem &&
      other.jarId == jarId &&
      other.jarName == jarName &&
      other.amount == amount;

  @override
  int get hashCode => Object.hash(jarId, jarName, amount);
}

/// Result of `POST /plan/distribute`: the wallet money split into the jars.
class Distribution {
  const Distribution({
    required this.amount,
    required this.items,
    this.transactions = const [],
  });

  factory Distribution.fromMap(Map<String, dynamic> map) => Distribution(
    amount: (map['amount'] as num?)?.toInt() ?? 0,
    items: [
      for (final item in map['items'] as List<dynamic>? ?? const [])
        DistributionItem.fromMap(item as Map<String, dynamic>),
    ],
    transactions: [
      for (final tx in map['transactions'] as List<dynamic>? ?? const [])
        MoneyTransaction.fromMap(tx as Map<String, dynamic>),
    ],
  );

  final int amount;
  final List<DistributionItem> items;
  final List<MoneyTransaction> transactions;
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
