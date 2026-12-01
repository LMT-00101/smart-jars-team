// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/skins/jars_colors.dart';
import '../../../core/money_format.dart';
import '../../../core/search_text.dart';
import '../../../core/strings.dart';
import '../../../data/models/bank.dart';
import '../../../shared/widgets/bank_logo.dart';
import '../../../shared/widgets/jar_avatar.dart';
import '../../../shared/widgets/transaction_tile.dart';
import '../../jars/providers.dart';
import '../../linked_banks/providers.dart';
import '../../receipts/providers.dart';
import '../../receipts/screens/receipts_screen.dart';
import '../providers.dart';

/// A screen or action of the app found by its name.
class SearchFeature {
  const SearchFeature(this.label, this.icon, this.location, {this.tab = false});

  final String label;
  final IconData icon;
  final String location;

  /// A bottom-nav tab (`go`) rather than a screen on top (`push`).
  final bool tab;
}

final searchFeatures = [
  SearchFeature(S.actionTransfer, Icons.send_outlined, Routes.transfer),
  SearchFeature(
    S.actionBankTransfer,
    Icons.account_balance_outlined,
    Routes.transferTo(toBank: true),
  ),
  const SearchFeature(S.actionReceive, Icons.qr_code_2, Routes.receive),
  const SearchFeature(
    S.actionTopUpWithdraw,
    Icons.swap_vert_circle_outlined,
    Routes.topupWithdraw,
  ),
  const SearchFeature(
    S.actionJarTransfer,
    Icons.compare_arrows,
    Routes.jarTransfer,
  ),
  const SearchFeature(S.actionRecordExpense, Icons.edit_note, Routes.expense),
  const SearchFeature(
    S.actionManageJars,
    Icons.savings_outlined,
    Routes.jars,
    tab: true,
  ),
  const SearchFeature(S.tabScan, Icons.qr_code_scanner, Routes.scan, tab: true),
  const SearchFeature(
    S.tabHistory,
    Icons.receipt_long_outlined,
    Routes.history,
    tab: true,
  ),
  const SearchFeature(
    S.notificationsTitle,
    Icons.notifications_outlined,
    Routes.notifications,
  ),
  const SearchFeature(S.featureLinkedBanks, Icons.add_card, Routes.linkedBanks),
  const SearchFeature(
    S.receiptsTitle,
    Icons.receipt_long_outlined,
    Routes.receipts,
  ),
  const SearchFeature(
    S.actionPhoneTopUp,
    Icons.phone_android,
    Routes.phoneTopup,
  ),
  const SearchFeature(
    S.accountSettings,
    Icons.manage_accounts_outlined,
    Routes.accountSettings,
  ),
  const SearchFeature(
    S.notificationSettings,
    Icons.notifications_outlined,
    Routes.notificationSettings,
  ),
  const SearchFeature(S.aboutApp, Icons.info_outline, Routes.about),
  const SearchFeature(
    S.scanReceiptTitle,
    Icons.document_scanner_outlined,
    Routes.receiptScan,
  ),
  const SearchFeature(
    S.tabSettings,
    Icons.settings_outlined,
    Routes.settings,
    tab: true,
  ),
];

bool _bankMatches(Bank bank, String query) {
  final q = normalizeSearch(query);
  return normalizeSearch(bank.shortName).contains(q) ||
      normalizeSearch(bank.code).contains(q) ||
      normalizeSearch(bank.name).contains(q) ||
      bank.bin.contains(q);
}

/// Search: banks (→ transfer to that bank), features, jars and the whole
/// transaction history (server search). Remembers the last 10 keywords.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();

  String get _query => _controller.text.trim();

  final ReceiptQuery _receiptQuery = (
    month: monthKey(DateTime.now()),
    category: null,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    setState(() {});
    ref.read(transactionSearchProvider.notifier).onChanged(text);
  }

  Future<void> _submit(String text) async {
    if (text.trim().isNotEmpty) {
      await ref.read(recentSearchesProvider.notifier).add(text);
    }
    await ref.read(transactionSearchProvider.notifier).submit(text);
  }

  void _useKeyword(String keyword) {
    _controller.text = keyword;
    _controller.selection = TextSelection.collapsed(offset: keyword.length);
    setState(() {});
    _submit(keyword);
  }

  /// Remembers the keyword, then opens [location].
  void _open(String location, {bool tab = false, Object? extra}) {
    if (_query.isNotEmpty) {
      ref.read(recentSearchesProvider.notifier).add(_query);
    }
    if (tab) {
      context.go(location);
    } else {
      context.push(location, extra: extra);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Keeps the (auto-dispose) search controller and its debounce timer alive
    // for the whole screen, also while the keyword is too short to show it.
    ref.watch(transactionSearchProvider);
    // Receipts of this month, loaded once for the screen and filtered locally.
    ref.watch(receiptsProvider(_receiptQuery));
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          // The MD1 app bar is dark/primary, so the field uses its white text.
          style: const TextStyle(color: Colors.white),
          cursorColor: Colors.white,
          decoration: InputDecoration(
            hintText: S.searchHint,
            hintStyle: const TextStyle(color: Colors.white70),
            border: InputBorder.none,
            filled: false,
            suffixIcon: _controller.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.clear, color: Colors.white),
                    onPressed: () {
                      _controller.clear();
                      _onChanged('');
                    },
                  ),
          ),
          onChanged: _onChanged,
          onSubmitted: _submit,
        ),
      ),
      body: _query.isEmpty ? _emptyView() : _resultsView(),
    );
  }

  Widget _emptyView() {
    final recent = ref.watch(recentSearchesProvider);
    final banks = ref.watch(banksProvider).value ?? const <Bank>[];
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        if (recent.isNotEmpty) ...[
          _Header(
            S.recentSearches,
            action: TextButton(
              onPressed: () =>
                  ref.read(recentSearchesProvider.notifier).clear(),
              child: const Text(S.clearRecentSearches),
            ),
          ),
          for (final keyword in recent)
            ListTile(
              leading: const Icon(Icons.history),
              title: Text(keyword),
              onTap: () => _useKeyword(keyword),
            ),
        ],
        if (banks.isNotEmpty) ...[
          const _Header(S.suggestedBanks),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final bank in banks.take(12))
                  ActionChip(
                    avatar: BankLogo(url: bank.logo, radius: 10),
                    label: Text(
                      bank.shortName,
                      style: theme.textTheme.bodySmall,
                    ),
                    onPressed: () =>
                        _open(Routes.transferTo(bankBin: bank.bin)),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _resultsView() {
    final query = _query;
    final features = searchFeatures
        .where((f) => searchMatches(f.label, query))
        .toList();
    final banks = (ref.watch(banksProvider).value ?? const <Bank>[])
        .where((b) => _bankMatches(b, query))
        .take(8)
        .toList();
    final jars = (ref.watch(jarsProvider).value ?? const [])
        .where((j) => searchMatches(j.name, query))
        .toList();
    final receipts =
        (ref.watch(receiptsProvider(_receiptQuery)).value?.items ?? const [])
            .where(
              (r) =>
                  searchMatches(r.merchant, query) ||
                  r.items.any((i) => searchMatches(i.name, query)),
            )
            .take(10)
            .toList();
    final colors = JarsColors.of(context);

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        if (features.isNotEmpty) ...[
          const _Header(S.searchFeatures),
          for (final f in features)
            ListTile(
              leading: Icon(f.icon),
              title: Text(f.label),
              onTap: () => _open(f.location, tab: f.tab),
            ),
        ],
        if (banks.isNotEmpty) ...[
          const _Header(S.searchBanks),
          for (final bank in banks)
            ListTile(
              leading: BankLogo(url: bank.logo),
              title: Text(bank.shortName),
              subtitle: Text(
                bank.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const Icon(Icons.send_outlined),
              onTap: () => _open(Routes.transferTo(bankBin: bank.bin)),
            ),
        ],
        if (jars.isNotEmpty) ...[
          const _Header(S.searchJars),
          for (final jar in jars)
            ListTile(
              leading: JarAvatar(icon: jar.icon, color: jar.color),
              title: Text(jar.name),
              trailing: Text(formatMoney(jar.balance)),
              onTap: () => _open(Routes.jars, tab: true),
            ),
        ],
        if (receipts.isNotEmpty) ...[
          const _Header(S.searchReceipts),
          for (final r in receipts)
            ListTile(
              leading: CircleAvatar(child: Icon(categoryIcon(r.category))),
              title: Text(r.merchant),
              subtitle: Text(S.expenseCategory(r.category)),
              trailing: Text(formatMoney(r.total)),
              onTap: () => _open(Routes.receiptDetail(r.id), extra: r),
            ),
        ],
        const _Header(S.searchTransactions),
        ..._transactionResults(query, colors),
      ],
    );
  }

  List<Widget> _transactionResults(String query, JarsColors colors) {
    Widget note(String text) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: colors.mutedText),
      ),
    );
    const loading = Padding(
      padding: EdgeInsets.all(16),
      child: Center(child: CircularProgressIndicator()),
    );

    if (query.length < TransactionSearchController.minLength) {
      return [note(S.searchTypeMore)];
    }
    final search = ref.watch(transactionSearchProvider);
    // Still waiting for the debounce of the current keyword.
    if (search.query != query || search.results == null) return [loading];
    return search.results!.when(
      data: (items) => items.isEmpty
          ? [note(S.searchNoResult)]
          : [
              for (final tx in items)
                TransactionTile(
                  transaction: tx,
                  onTap: () =>
                      _open(Routes.transactionDetail(tx.id), extra: tx),
                ),
            ],
      error: (e, _) => [note(S.errorMessage(e))],
      loading: () => [loading],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.title, {this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleSmall),
          ),
          ?action,
        ],
      ),
    );
  }
}
