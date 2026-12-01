import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/jar.dart';
import '../../data/providers.dart';
import '../auth/providers.dart';
import '../plan/providers.dart';
import '../stats/providers.dart';
import '../history/providers.dart';

/// The user's jars, loaded from `GET /jars`. Reloaded on pull-to-refresh and
/// after every change (no realtime). Mutations throw `AppException` for the UI.
class JarsController extends AsyncNotifier<List<Jar>> {
  @override
  Future<List<Jar>> build() => ref.watch(jarRepositoryProvider).listJars();

  /// Reloads, keeping the current list on screen while loading.
  Future<void> refresh() async {
    state = await AsyncValue.guard(
      () => ref.read(jarRepositoryProvider).listJars(),
    );
  }

  Future<void> create({
    required String name,
    required String icon,
    required String color,
    required bool isSavings,
  }) async {
    await ref
        .read(jarRepositoryProvider)
        .createJar(name: name, icon: icon, color: color, isSavings: isSavings);
    await refresh();
  }

  Future<void> edit(
    String id, {
    String? name,
    String? icon,
    String? color,
    bool? isSavings,
  }) async {
    await ref
        .read(jarRepositoryProvider)
        .updateJar(
          id,
          name: name,
          icon: icon,
          color: color,
          isSavings: isSavings,
        );
    await refresh();
  }

  Future<void> remove(String id) async {
    await ref.read(jarRepositoryProvider).deleteJar(id);
    await refresh();
  }
}

final jarsProvider = AsyncNotifierProvider<JarsController, List<Jar>>(
  JarsController.new,
);

/// Whether the wallet balance on Home is masked; persisted in preferences.
class BalanceHiddenController extends Notifier<bool> {
  @override
  bool build() => ref.read(prefsServiceProvider).balanceHidden;

  Future<void> toggle() async {
    state = !state;
    await ref.read(prefsServiceProvider).setBalanceHidden(state);
  }
}

final balanceHiddenProvider = NotifierProvider<BalanceHiddenController, bool>(
  BalanceHiddenController.new,
);

/// Reloads everything that shows balances (jars, wallet, history) after a money
/// operation. The operation already succeeded, so reload errors are ignored
/// (the screens offer pull-to-refresh).
Future<void> reloadBalances(WidgetRef ref) async {
  ref.invalidate(jarsProvider);
  ref.invalidate(historyProvider);
  ref.invalidate(planProgressProvider);
  ref.invalidate(planProvider);
  ref.invalidate(monthlyStatsProvider);
  ref.invalidate(spendByJarProvider);
  try {
    await ref.read(sessionProvider.notifier).refreshProfile();
  } catch (_) {}
}
