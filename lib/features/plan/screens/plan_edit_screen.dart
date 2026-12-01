// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/skins/jars_colors.dart';
import '../../../core/money_format.dart';
import '../../../core/plan_math.dart';
import '../../../core/strings.dart';
import '../../../data/models/plan.dart';
import '../../../shared/widgets/amount_field.dart';
import '../../../shared/widgets/jar_avatar.dart';
import '../../../shared/widgets/primary_button.dart';
import '../providers.dart';

/// "Sửa kế hoạch": expected income and a percent per jar. Saving is only
/// possible when the percents total exactly 100.
class PlanEditScreen extends ConsumerWidget {
  const PlanEditScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(planProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(S.planEditTitle)),
      body: plan.when(
        data: (p) => _PlanForm(plan: p),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(S.errorMessage(error), textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => ref.invalidate(planProvider),
                  child: const Text(S.retry),
                ),
              ],
            ),
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class _PlanForm extends ConsumerStatefulWidget {
  const _PlanForm({required this.plan});

  final Plan plan;

  @override
  ConsumerState<_PlanForm> createState() => _PlanFormState();
}

class _PlanFormState extends ConsumerState<_PlanForm> {
  late final List<PlanJar> _jars;
  late final Map<String, TextEditingController> _controllers;
  late Map<String, int> _percents;
  int? _income;

  /// Rebuilds the income field when "Dùng tỷ lệ 6 hũ" is not involved (kept
  /// for symmetry; the income is never overwritten by the defaults).
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final items = widget.plan.items;
    _jars = [
      for (var i = 0; i < items.length; i++)
        PlanJar(
          id: items[i].jarId,
          name: items[i].jarName,
          order: i,
          isSavings: items[i].isSavings,
        ),
    ];
    _percents = {for (final i in items) i.jarId: i.percent};
    _income = widget.plan.income;
    _controllers = {
      for (final i in items)
        i.jarId: TextEditingController(text: '${i.percent}'),
    };
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  int get _total => _percents.values.fold(0, (a, b) => a + b);

  bool get _canSave => _total == 100 && (_income ?? 0) > 0 && !_busy;

  void _setPercent(String jarId, int value, {bool updateText = true}) {
    final v = value.clamp(0, 100);
    setState(() => _percents[jarId] = v);
    if (updateText) {
      final text = '$v';
      _controllers[jarId]!.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  void _useDefaults() {
    final defaults = defaultPercents(_jars);
    for (final jar in _jars) {
      _setPercent(jar.id, defaults[jar.id] ?? 0);
    }
  }

  Future<void> _save() async {
    final income = _income;
    if (!_canSave || income == null) return;
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await savePlan(
        ref,
        income: income,
        percents: {
          for (final e in _percents.entries)
            if (e.value > 0) e.key: e.value,
        },
      );
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(S.planSaved)));
      if (router.canPop()) {
        router.pop();
      } else if (mounted) {
        setState(() => _busy = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = S.errorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    final total = _total;
    final ok = total == 100;
    final amounts = (_income ?? 0) > 0
        ? expectedAmounts(_income!, _jars, _percents)
        : const <String, int>{};
    final barColor = ok ? colors.success : colors.danger;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AmountField(
              label: S.planIncomeLabel,
              initialValue: widget.plan.income,
              enabled: !_busy,
              onChanged: (v) => setState(() => _income = v),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    S.planJarsHeader,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  key: const ValueKey('plan-use-defaults'),
                  onPressed: _busy ? null : _useDefaults,
                  child: const Text(S.planUseDefaults),
                ),
              ],
            ),
            for (final item in widget.plan.items) _jarRow(item, amounts),
            const SizedBox(height: 12),
            Text(
              S.planAssigned(total),
              key: const ValueKey('plan-assigned'),
              style: theme.textTheme.titleSmall?.copyWith(
                color: barColor,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(colors.radiusSmall),
              child: LinearProgressIndicator(
                key: const ValueKey('plan-assigned-bar'),
                value: (total / 100).clamp(0.0, 1.0),
                minHeight: 10,
                color: barColor,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
            if (!ok) ...[
              const SizedBox(height: 6),
              Text(
                total < 100
                    ? S.planUnassigned(100 - total)
                    : S.planPercentMustBe100,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.danger,
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 16),
            PrimaryButton(
              label: S.planSave,
              onPressed: _canSave ? _save : null,
              loading: _busy,
            ),
          ],
        ),
      ),
    );
  }

  Widget _jarRow(PlanItem item, Map<String, int> amounts) {
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    final percent = _percents[item.jarId] ?? 0;
    final amount = amounts[item.jarId];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          JarAvatar(icon: item.icon, color: item.color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.jarName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
                Text(
                  amount == null ? '—' : formatMoney(amount),
                  key: ValueKey('plan-amount-${item.jarId}'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.mutedText,
                  ),
                ),
              ],
            ),
          ),
          // [ − 55 % + ], right-aligned. The field is wide enough for "100".
          IconButton(
            key: ValueKey('plan-dec-${item.jarId}'),
            tooltip: S.planDecrease,
            visualDensity: VisualDensity.compact,
            iconSize: 22,
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            padding: EdgeInsets.zero,
            onPressed: _busy || percent <= 0
                ? null
                : () => _setPercent(item.jarId, percent - 1),
            icon: const Icon(Icons.remove_circle_outline),
          ),
          SizedBox(
            width: 68,
            child: TextField(
              key: ValueKey('plan-percent-${item.jarId}'),
              controller: _controllers[item.jarId],
              enabled: !_busy,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall,
              keyboardType: TextInputType.number,
              maxLength: 3,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                // Only whole percents from 0 to 100.
                TextInputFormatter.withFunction(
                  (old, value) =>
                      (int.tryParse(value.text) ?? 0) > 100 ? old : value,
                ),
              ],
              decoration: const InputDecoration(
                isDense: true,
                counterText: '',
                // Little padding: the digits get the whole width.
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 10,
                ),
              ),
              onChanged: (text) => _setPercent(
                item.jarId,
                int.tryParse(text) ?? 0,
                updateText: false,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: Text(S.planPercentHint, style: theme.textTheme.titleSmall),
          ),
          IconButton(
            key: ValueKey('plan-inc-${item.jarId}'),
            tooltip: S.planIncrease,
            visualDensity: VisualDensity.compact,
            iconSize: 22,
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            padding: EdgeInsets.zero,
            onPressed: _busy || percent >= 100
                ? null
                : () => _setPercent(item.jarId, percent + 1),
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
    );
  }
}
