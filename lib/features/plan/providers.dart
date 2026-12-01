import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/plan.dart';
import '../../data/providers.dart';

/// This month's plan vs. reality. Reloaded when the screen opens, on
/// pull-to-refresh, after spending (see `reloadBalances`) and when the poller
/// sees a new notification.
class PlanProgressController extends AsyncNotifier<PlanProgress> {
  @override
  Future<PlanProgress> build() => ref.watch(planRepositoryProvider).progress();

  Future<void> refresh() async {
    state = await AsyncValue.guard(
      () => ref.read(planRepositoryProvider).progress(),
    );
  }
}

final planProgressProvider =
    AsyncNotifierProvider<PlanProgressController, PlanProgress>(
      PlanProgressController.new,
    );

/// The plan for editing (the saved one, or the defaults).
final planProvider = FutureProvider.autoDispose<Plan>(
  (ref) => ref.watch(planRepositoryProvider).getPlan(),
);

/// Saves the plan, then reloads the progress view.
Future<void> savePlan(
  WidgetRef ref, {
  required int income,
  required Map<String, int> percents,
}) async {
  await ref
      .read(planRepositoryProvider)
      .savePlan(income: income, percents: percents);
  // `planProvider` is autoDispose: it reloads the next time the editor opens
  // (invalidating it here would flash a spinner over the form being closed).
  await ref.read(planProgressProvider.notifier).refresh();
}
