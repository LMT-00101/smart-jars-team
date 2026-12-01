import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/stats.dart';
import '../../data/providers.dart';

/// Months shown in the bar chart (ending with the current month).
const statsMonths = 6;

/// Income / spending of the last [statsMonths] months. Reloaded after money
/// operations (see `reloadBalances`) and on pull-to-refresh.
final monthlyStatsProvider = FutureProvider<MonthlyStats>(
  (ref) => ref.watch(statsRepositoryProvider).monthly(months: statsMonths),
);

/// Spending of one month (`YYYY-MM`) by jar / wallet / card.
final spendByJarProvider = FutureProvider.family<SpendByJar, String>(
  (ref, month) => ref.watch(statsRepositoryProvider).byJar(month: month),
);
