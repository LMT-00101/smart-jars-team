// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/router.dart';
import '../../../app/skins/jars_colors.dart';
import '../../../core/jar_style.dart';
import '../../../core/money_format.dart';
import '../../../core/strings.dart';
import '../../../core/validators.dart';
import '../../../data/models/jar.dart';
import '../../../data/models/receipt.dart';
import '../../../data/models/transfer_endpoint.dart';
import '../../../data/providers.dart';
import '../../../data/services/receipt_scanner.dart';
import '../../../shared/widgets/amount_field.dart';
import '../../../shared/widgets/info_row.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/snack.dart';
import '../../../shared/widgets/source_picker.dart';
import '../../jars/providers.dart';
import '../providers.dart';

/// What the scan screen hands to the review screen.
class ReceiptReviewArgs {
  const ReceiptReviewArgs({
    required this.draft,
    this.photo,
    this.fellBack = false,
  });

  final ReceiptDraft draft;
  final ReceiptPhoto? photo;

  /// Read on the device because the server could not.
  final bool fellBack;
}

/// Date to show for a draft: the receipt day, or today when it is missing,
/// in the future or more than a year ago.
DateTime initialReceiptDate(DateTime? read, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  if (read == null) return today;
  final day = DateTime(read.year, read.month, read.day);
  final oldest = DateTime(today.year - 1, today.month, today.day);
  return day.isAfter(today) || day.isBefore(oldest) ? today : day;
}

/// "Xem lại hóa đơn": every field read from the photo can be corrected; the
/// shop name and the jar are required, the total must fit in the jar.
/// Saving = `POST /receipts` (jar debited + expense + receipt in one go).
class ReceiptReviewScreen extends ConsumerWidget {
  const ReceiptReviewScreen({super.key, required this.args});

  final ReceiptReviewArgs args;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jars = ref.watch(jarsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(S.reviewReceiptTitle)),
      body: jars.when(
        data: (list) => list.isEmpty
            ? const Center(child: Text(S.noJarWithMoney))
            : _ReviewForm(args: args, jars: list),
        error: (error, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(S.errorMessage(error), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => ref.invalidate(jarsProvider),
                child: const Text(S.retry),
              ),
            ],
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

/// One editable line of the receipt.
class _ItemRow {
  _ItemRow({String name = '', int qty = 1, int? amount})
    : name = TextEditingController(text: name),
      qty = TextEditingController(text: '$qty'),
      amount = TextEditingController(
        text: amount == null || amount == 0 ? '' : formatAmount(amount),
      );

  final TextEditingController name;
  final TextEditingController qty;
  final TextEditingController amount;

  int get qtyValue => int.tryParse(qty.text) ?? 1;
  int get amountValue => parseMoney(amount.text) ?? 0;

  void dispose() {
    name.dispose();
    qty.dispose();
    amount.dispose();
  }
}

class _ReviewForm extends ConsumerStatefulWidget {
  const _ReviewForm({required this.args, required this.jars});

  final ReceiptReviewArgs args;
  final List<Jar> jars;

  @override
  ConsumerState<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends ConsumerState<_ReviewForm> {
  static final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');

  final _formKey = GlobalKey<FormState>();
  final _merchantKey = GlobalKey<FormFieldState<String>>();
  late final TextEditingController _merchant;
  final _note = TextEditingController();
  late DateTime _date;
  JarEndpoint? _jar;
  late String _category;
  late final List<_ItemRow> _items;
  int? _total;

  /// Bumped to rebuild the total field with a new initial value.
  int _totalVersion = 0;
  bool _busy = false;

  ReceiptDraft get _draft => widget.args.draft;

  @override
  void initState() {
    super.initState();
    _merchant = TextEditingController(text: _draft.merchant ?? '');
    _date = initialReceiptDate(_draft.purchasedAt, DateTime.now());
    _category = expenseCategories.contains(_draft.category)
        ? _draft.category
        : 'other';
    _items = [
      for (final i in _draft.items)
        _ItemRow(name: i.name, qty: i.qty, amount: i.amount),
    ];
    _total = _draft.total;
    // Default jar: the first one that can pay the total.
    final total = _total ?? 1;
    final jar = widget.jars.where((j) => j.balance >= total).firstOrNull;
    _jar = jar == null ? null : JarEndpoint(jar.id);
  }

  @override
  void dispose() {
    _merchant.dispose();
    _note.dispose();
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  int? get _jarBalance => _jar == null
      ? null
      : endpointBalance(_jar!, walletBalance: 0, jars: widget.jars);

  int get _itemsSum => _items.fold(0, (sum, i) => sum + i.amountValue);

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(today.year - 1, today.month, today.day),
      lastDate: today,
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _addItem() => setState(() => _items.add(_ItemRow()));

  void _removeItem(int index) {
    setState(() => _items.removeAt(index).dispose());
  }

  void _useItemsSum() {
    setState(() {
      _total = _itemsSum;
      _totalVersion++;
    });
  }

  /// Subtotal/discount read from the receipt, kept only when consistent.
  ({int? subtotal, int? discount}) get _subtotalAndDiscount {
    final subtotal = _draft.subtotal;
    final discount = _draft.discount;
    if (subtotal == null || subtotal <= 0) {
      return (subtotal: null, discount: null);
    }
    if (discount != null && (discount < 0 || discount > subtotal)) {
      return (subtotal: subtotal, discount: null);
    }
    return (subtotal: subtotal, discount: discount);
  }

  Future<void> _save() async {
    // Every field stays built (Column, not a lazy ListView), so this checks
    // the whole form even when the top is scrolled out of view.
    final valid = _formKey.currentState!.validate();
    final merchant = _merchant.text.trim();
    if (merchant.isEmpty) {
      // Bring the required shop name back into view with its error.
      _merchantKey.currentState?.validate();
      final fieldContext = _merchantKey.currentContext;
      if (fieldContext != null) {
        await Scrollable.ensureVisible(
          fieldContext,
          duration: const Duration(milliseconds: 300),
        );
      }
      return;
    }
    final jar = _jar;
    final total = _total;
    if (!valid || jar == null || total == null) return;
    setState(() => _busy = true);
    try {
      String? image;
      final photo = widget.args.photo;
      if (photo != null) {
        try {
          final jpeg = await ref.read(imageCompressorProvider)(photo.bytes);
          if (jpeg != null) image = base64Encode(jpeg);
        } catch (_) {
          // Saved without image.
        }
      }
      final parts = _subtotalAndDiscount;
      final result = await ref
          .read(receiptRepositoryProvider)
          .create(
            NewReceipt(
              jarId: jar.jarId,
              merchant: merchant,
              purchasedAt: _date,
              total: total,
              subtotal: parts.subtotal,
              discount: parts.discount,
              items: [
                for (final i in _items)
                  ReceiptItem(
                    name: i.name.text.trim(),
                    qty: i.qtyValue,
                    amount: i.amountValue,
                  ),
              ],
              category: _category,
              note: _note.text,
              imageBase64: image,
              ocrSource: _draft.ocrSource,
              rawText: _draft.rawText,
            ),
          );
      await reloadBalances(ref);
      ref.invalidate(receiptsProvider);
      if (mounted) {
        context.pushReplacement(Routes.result, extra: result.transaction);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, S.receiptSaveError(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    final balance = _jarBalance;
    final parts = _subtotalAndDiscount;

    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              color: widget.args.fellBack
                  ? theme.colorScheme.errorContainer
                  : theme.colorScheme.secondaryContainer,
              child: ListTile(
                leading: Icon(
                  widget.args.fellBack ? Icons.warning_amber : Icons.fact_check,
                ),
                title: Text(
                  widget.args.fellBack
                      ? S.reviewOfflineBanner
                      : S.reviewGeminiBanner,
                ),
                subtitle: Text(
                  '${S.readBy}: ${S.ocrSourceLabel(_draft.ocrSource)}',
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: _merchantKey,
              controller: _merchant,
              enabled: !_busy,
              maxLength: 100,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: S.merchant),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? S.merchantRequired : null,
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: _busy ? null : _pickDate,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: S.purchaseDate,
                  suffixIcon: Icon(Icons.calendar_today),
                ),
                child: Text(
                  _dateFormat.format(_date),
                  key: const ValueKey('receipt-date'),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SourcePicker(
              label: S.receiptJar,
              hint: S.pickJar,
              includeWallet: false,
              jars: widget.jars,
              walletBalance: 0,
              value: _jar,
              onChanged: (v) =>
                  setState(() => _jar = v is JarEndpoint ? v : null),
              validator: (v) => v == null ? S.pickJar : null,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(
                labelText: S.expenseCategoryLabel,
              ),
              items: [
                for (final c in expenseCategories)
                  DropdownMenuItem(value: c, child: Text(S.expenseCategory(c))),
              ],
              onChanged: _busy
                  ? null
                  : (v) => setState(() => _category = v ?? 'other'),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    S.receiptItems,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                TextButton.icon(
                  onPressed: _busy ? null : _addItem,
                  icon: const Icon(Icons.add),
                  label: const Text(S.addItem),
                ),
              ],
            ),
            if (_items.isEmpty)
              Text(
                S.receiptNoItems,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.mutedText,
                ),
              ),
            for (var i = 0; i < _items.length; i++)
              _ItemEditor(
                key: ObjectKey(_items[i]),
                item: _items[i],
                enabled: !_busy,
                onChanged: () => setState(() {}),
                onRemove: () => _removeItem(i),
              ),
            if (_items.isNotEmpty)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      S.itemsSum(formatMoney(_itemsSum)),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  TextButton(
                    onPressed: _busy || _itemsSum == 0 ? null : _useItemsSum,
                    child: const Text(S.useItemsTotal),
                  ),
                ],
              ),
            const SizedBox(height: 16),
            if (parts.subtotal != null) ...[
              InfoRow(S.subtotal, value: formatMoney(parts.subtotal!)),
              if (parts.discount != null)
                InfoRow(S.discount, value: formatMoney(parts.discount!)),
              const SizedBox(height: 8),
            ],
            AmountField(
              key: ValueKey('total-$_totalVersion'),
              label: S.receiptTotal,
              initialValue: _total,
              enabled: !_busy,
              onChanged: (v) => _total = v,
              helperText: balance == null
                  ? null
                  : S.availableBalance(formatMoney(balance)),
              validator: (v) {
                final error = Validators.amount(v);
                if (error != null) return error;
                if (balance != null && v! > balance) {
                  return S.jarBalanceNotEnough;
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _note,
              enabled: !_busy,
              maxLength: 200,
              decoration: const InputDecoration(
                labelText: S.note,
                hintText: S.noteHint,
              ),
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: S.saveReceipt,
              onPressed: _save,
              loading: _busy,
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemEditor extends StatelessWidget {
  const _ItemEditor({
    super.key,
    required this.item,
    required this.enabled,
    required this.onChanged,
    required this.onRemove,
  });

  final _ItemRow item;
  final bool enabled;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: TextFormField(
              controller: item.name,
              enabled: enabled,
              decoration: const InputDecoration(labelText: S.itemName),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? S.itemNameRequired : null,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 56,
            child: TextFormField(
              controller: item.qty,
              enabled: enabled,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              decoration: const InputDecoration(labelText: S.itemQty),
              validator: (v) =>
                  (int.tryParse(v ?? '') ?? 0) < 1 ? S.itemQty : null,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 120,
            child: TextFormField(
              controller: item.amount,
              enabled: enabled,
              keyboardType: TextInputType.number,
              inputFormatters: [ThousandsInputFormatter()],
              decoration: const InputDecoration(
                labelText: S.itemAmount,
                suffixText: S.currencySuffix,
              ),
              onChanged: (_) => onChanged(),
            ),
          ),
          IconButton(
            tooltip: S.removeItem,
            onPressed: enabled ? onRemove : null,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }
}
