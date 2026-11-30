// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/router.dart';
import '../../../core/jar_style.dart';
import '../../../core/money_format.dart';
import '../../../core/strings.dart';
import '../../../core/validators.dart';
import '../../../data/models/jar.dart';
import '../../../data/models/transfer_endpoint.dart';
import '../../../data/providers.dart';
import '../../../shared/widgets/amount_field.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/snack.dart';
import '../../../shared/widgets/source_picker.dart';
import '../../jars/providers.dart';

/// `spentAt` to send for a date picked in the form: none for today (the
/// server uses "now"), otherwise noon of that day in local time.
DateTime? spentAtFor(DateTime picked, DateTime now) {
  final isToday =
      picked.year == now.year &&
      picked.month == now.month &&
      picked.day == now.day;
  return isToday ? null : DateTime(picked.year, picked.month, picked.day, 12);
}

/// "Ghi nhận chi tiêu": spend from a jar with a category, date and note.
class ExpenseScreen extends ConsumerWidget {
  const ExpenseScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jars = ref.watch(jarsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(S.expenseTitle)),
      body: jars.when(
        data: (list) => list.isEmpty
            ? const Center(child: Text(S.noJarWithMoney))
            : _ExpenseForm(jars: list),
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

class _ExpenseForm extends ConsumerStatefulWidget {
  const _ExpenseForm({required this.jars});

  final List<Jar> jars;

  @override
  ConsumerState<_ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends ConsumerState<_ExpenseForm> {
  static final DateFormat _dateFormat = DateFormat('dd/MM/yyyy');

  final _formKey = GlobalKey<FormState>();
  final _note = TextEditingController();
  late TransferEndpoint? _jar;
  int? _amount;
  String _category = expenseCategories.first;
  DateTime _date = DateTime.now();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Default: the first jar that has money, else the first jar.
    final jar =
        widget.jars.where((j) => j.balance > 0).firstOrNull ??
        widget.jars.first;
    _jar = JarEndpoint(jar.id);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  int? get _jarBalance => _jar == null
      ? null
      : endpointBalance(_jar!, walletBalance: 0, jars: widget.jars);

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 1, now.month, now.day),
      lastDate: now,
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final tx = await ref
          .read(expenseRepositoryProvider)
          .recordExpense(
            jarId: (_jar! as JarEndpoint).jarId,
            amount: _amount!,
            category: _category,
            note: _note.text,
            spentAt: spentAtFor(_date, DateTime.now()),
          );
      await reloadBalances(ref);
      if (mounted) context.pushReplacement(Routes.result, extra: tx);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, S.errorMessage(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final balance = _jarBalance;
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          OutlinedButton.icon(
            onPressed: () => context.push(Routes.receiptScan),
            icon: const Icon(Icons.document_scanner_outlined),
            label: const Text(S.scanReceipt),
          ),
          const SizedBox(height: 16),
          SourcePicker(
            label: S.expenseJar,
            hint: S.pickJar,
            includeWallet: false,
            jars: widget.jars,
            walletBalance: 0,
            value: _jar,
            onChanged: (v) => setState(() => _jar = v),
            validator: (v) => v == null ? S.pickJar : null,
          ),
          const SizedBox(height: 16),
          AmountField(
            enabled: !_busy,
            onChanged: (v) => _amount = v,
            helperText: balance == null
                ? null
                : S.availableBalance(formatMoney(balance)),
            validator: (v) => Validators.amount(v, max: balance),
          ),
          const SizedBox(height: 16),
          Text(S.expenseCategoryLabel, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final code in expenseCategories)
                ChoiceChip(
                  label: Text(S.expenseCategory(code)),
                  selected: code == _category,
                  onSelected: _busy
                      ? null
                      : (_) => setState(() => _category = code),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.calendar_today_outlined),
            title: const Text(S.expenseDate),
            trailing: Text(
              _dateFormat.format(_date),
              style: theme.textTheme.bodyLarge,
            ),
            onTap: _busy ? null : _pickDate,
          ),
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
            label: S.saveExpense,
            onPressed: _submit,
            loading: _busy,
          ),
        ],
      ),
    );
  }
}
