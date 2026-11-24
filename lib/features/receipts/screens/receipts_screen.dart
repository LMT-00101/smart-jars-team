// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/router.dart';
import '../../../app/skins/jars_colors.dart';
import '../../../core/jar_style.dart';
import '../../../core/money_format.dart';
import '../../../core/strings.dart';
import '../../../data/models/receipt.dart';
import '../providers.dart';

/// Icon of an expense category.
IconData categoryIcon(String category) => switch (category) {
  'food' => Icons.restaurant,
  'transport' => Icons.directions_car_outlined,
  'shopping' => Icons.shopping_bag_outlined,
  'bills' => Icons.receipt_outlined,
  'entertainment' => Icons.movie_outlined,
  'health' => Icons.medical_services_outlined,
  'education' => Icons.school_outlined,
  _ => Icons.category_outlined,
};

/// "Hóa đơn": receipts of a month (by purchase date), total per category,
/// filter by category, previous/next month.
class ReceiptsScreen extends ConsumerStatefulWidget {
  const ReceiptsScreen({super.key, this.now});

  /// Today (tests); defaults to the device clock.
  final DateTime? now;

  @override
  ConsumerState<ReceiptsScreen> createState() => _ReceiptsScreenState();
}

class _ReceiptsScreenState extends ConsumerState<ReceiptsScreen> {
  late final DateTime _currentMonth;
  late DateTime _month;
  String? _category;

  @override
  void initState() {
    super.initState();
    final now = widget.now ?? DateTime.now();
    _currentMonth = DateTime(now.year, now.month);
    _month = _currentMonth;
  }

  ReceiptQuery get _query => (month: monthKey(_month), category: _category);

  void _moveMonth(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(receiptsProvider(_query));
    final theme = Theme.of(context);
    final atCurrent = !_month.isBefore(_currentMonth);

    return Scaffold(
      appBar: AppBar(title: const Text(S.receiptsTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(Routes.receiptScan),
        icon: const Icon(Icons.document_scanner_outlined),
        label: const Text(S.scanReceipt),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(receiptsProvider(_query).future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: S.previousMonth,
                  onPressed: () => _moveMonth(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    S.monthLabel(_month.month, _month.year),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: S.nextMonth,
                  onPressed: atCurrent ? null : () => _moveMonth(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...async.when(
              data: (list) => _content(list),
              error: (e, _) => [
                const SizedBox(height: 48),
                Text(S.errorMessage(e), textAlign: TextAlign.center),
                const SizedBox(height: 16),
                Center(
                  child: FilledButton(
                    onPressed: () => ref.invalidate(receiptsProvider(_query)),
                    child: const Text(S.retry),
                  ),
                ),
              ],
              loading: () => const [
                SizedBox(height: 48),
                Center(child: CircularProgressIndicator()),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(ReceiptList list) {
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    final categories = [
      for (final c in expenseCategories)
        if ((list.byCategory[c] ?? 0) > 0 || c == _category) c,
    ];
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(S.receiptsMonthTotal, style: theme.textTheme.labelLarge),
              const SizedBox(height: 4),
              Text(
                formatMoney(list.total),
                key: const ValueKey('receipts-total'),
                style: theme.textTheme.headlineSmall,
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          FilterChip(
            label: const Text(S.allCategories),
            selected: _category == null,
            onSelected: (_) => setState(() => _category = null),
          ),
          for (final c in categories)
            FilterChip(
              avatar: Icon(categoryIcon(c), size: 18),
              label: Text(
                '${S.expenseCategory(c)} · ${formatMoney(list.byCategory[c] ?? 0)}',
              ),
              selected: _category == c,
              onSelected: (selected) =>
                  setState(() => _category = selected ? c : null),
            ),
        ],
      ),
      const SizedBox(height: 8),
      if (list.items.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 48),
          child: Text(
            S.receiptsEmpty,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.mutedText,
            ),
          ),
        )
      else
        for (final r in list.items) ReceiptTile(receipt: r),
    ];
  }
}

/// One receipt in a list; opens its detail.
class ReceiptTile extends StatelessWidget {
  const ReceiptTile({super.key, required this.receipt});

  final Receipt receipt;

  static final DateFormat _date = DateFormat('dd/MM/yyyy');

  @override
  Widget build(BuildContext context) {
    final r = receipt;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(child: Icon(categoryIcon(r.category))),
      title: Text(r.merchant, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${_date.format(r.purchasedAt)} · ${S.expenseCategory(r.category)}',
      ),
      trailing: Text(
        formatMoney(r.total),
        style: Theme.of(context).textTheme.titleSmall,
      ),
      onTap: () => context.push(Routes.receiptDetail(r.id), extra: r),
    );
  }
}
