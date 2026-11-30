import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/money_transaction.dart';
import '../../data/providers.dart';

/// Last search keywords (newest first, at most 10), stored in preferences.
class RecentSearchesController extends Notifier<List<String>> {
  @override
  List<String> build() => ref.read(prefsServiceProvider).recentSearches;

  Future<void> add(String keyword) async {
    await ref.read(prefsServiceProvider).addRecentSearch(keyword);
    state = ref.read(prefsServiceProvider).recentSearches;
  }

  Future<void> clear() async {
    await ref.read(prefsServiceProvider).clearRecentSearches();
    state = const [];
  }
}

final recentSearchesProvider =
    NotifierProvider<RecentSearchesController, List<String>>(
      RecentSearchesController.new,
    );

/// Last transaction search sent to the server and its result.
class TransactionSearchState {
  const TransactionSearchState({this.query, this.results});

  /// Keyword of the last request (trimmed); null before the first one.
  final String? query;

  /// Null before the first request.
  final AsyncValue<List<MoneyTransaction>>? results;
}

/// Server-side transaction search (`GET /transactions/search`). Every call
/// costs Firestore reads, so it only searches keywords of at least
/// [minLength] characters, waits [debounce] after the last keystroke
/// ([submit] searches at once) and never repeats the last keyword.
class TransactionSearchController extends Notifier<TransactionSearchState> {
  static const minLength = 2;
  static const debounce = Duration(milliseconds: 600);

  Timer? _timer;

  @override
  TransactionSearchState build() {
    ref.onDispose(() => _timer?.cancel());
    return const TransactionSearchState();
  }

  /// Text changed: search after [debounce] if it is long enough.
  void onChanged(String text) {
    _timer?.cancel();
    final query = text.trim();
    if (query.length < minLength) return;
    _timer = Timer(debounce, () => _search(query));
  }

  /// Enter pressed: search now.
  Future<void> submit(String text) async {
    _timer?.cancel();
    final query = text.trim();
    if (query.length < minLength) return;
    await _search(query);
  }

  Future<void> _search(String query) async {
    // Same keyword as the last request: keep its result (unless it failed).
    if (query == state.query && state.results?.hasError != true) return;
    state = TransactionSearchState(query: query, results: const AsyncLoading());
    final results = await AsyncValue.guard(
      () => ref.read(transactionRepositoryProvider).search(query),
    );
    // A newer keyword may have been sent meanwhile.
    if (state.query == query) {
      state = TransactionSearchState(query: query, results: results);
    }
  }
}

final transactionSearchProvider =
    NotifierProvider.autoDispose<
      TransactionSearchController,
      TransactionSearchState
    >(TransactionSearchController.new);
