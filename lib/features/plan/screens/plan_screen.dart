// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/skins/jars_colors.dart';
import '../../../core/money_format.dart';
import '../../../core/strings.dart';
import '../../../core/tx_format.dart';
import '../../../data/models/plan.dart';
import '../../../shared/widgets/jar_avatar.dart';
import '../../../shared/widgets/progress_bar.dart';
import '../providers.dart';
import '../widgets/distribute_sheet.dart';

/// "Kế hoạch tháng": plan vs. reality of the current month.
class PlanScreen extends ConsumerStatefulWidget {
  const PlanScreen({super.key});

  @override
  ConsumerState<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends ConsumerState<PlanScreen> {
  @override
  void initState() {
    super.initState();
    // Reload on open (spending may have changed since the last load).
    Future.microtask(() {
      if (mounted) ref.invalidate(planProgressProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(planProgressProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(S.planTitle)),
      body: progress.when(
        data: (p) => RefreshIndicator(
          onRefresh: () => ref.read(planProgressProvider.notifier).refresh(),
          child: p.hasPlan ? _PlanView(progress: p) : const _IntroView(),
        ),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(S.errorMessage(error), textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => ref.invalidate(planProgressProvider),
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

/// No plan yet: two lines about the 6-jar method and a button.
class _IntroView extends StatelessWidget {
  const _IntroView();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 32),
        Icon(
          Icons.event_note_outlined,
          size: 64,
          color: theme.colorScheme.primary,
        ),
        const SizedBox(height: 16),
        Text(
          S.planIntroTitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text(
          S.planIntroBody,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: JarsColors.of(context).mutedText,
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          key: const ValueKey('plan-create'),
          onPressed: () => context.push(Routes.planEdit),
          child: const Text(S.planCreate),
        ),
      ],
    );
  }
}

class _PlanView extends ConsumerWidget {
  const _PlanView({required this.progress});

  final PlanProgress progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    final now = DateTime.now();
    final t = progress.totals;
    final over = t.spendingRemaining < 0;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  S.planMonth(now.month, now.year),
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                _SummaryRow(
                  label: S.planExpectedIncome,
                  value: formatMoney(progress.income ?? 0),
                ),
                _SummaryRow(
                  label: S.planSpentOfPlanned,
                  value:
                      '${formatMoney(t.spendingUsed)} / ${formatMoney(t.spendingPlanned)}',
                ),
                _SummaryRow(
                  label: over ? S.planOverLabel : S.planRemainingToSpend,
                  value: formatMoney(t.spendingRemaining.abs()),
                  bold: true,
                  color: over ? colors.danger : null,
                  valueKey: const ValueKey('plan-total-remaining'),
                ),
              ],
            ),
          ),
        ),
        if (progress.unassigned > 0) ...[
          const SizedBox(height: 8),
          Card(
            color: colors.warning.withValues(alpha: 0.15),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: colors.warning),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          S.planUnassigned(progress.unassigned),
                          key: const ValueKey('plan-unassigned'),
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          S.planUnassignedHint,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                key: const ValueKey('plan-distribute'),
                onPressed: progress.unassigned > 0
                    ? null
                    : () => showDistributeSheet(context),
                icon: const Icon(Icons.call_split),
                label: const Text(S.planDistributeButton),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                key: const ValueKey('plan-edit'),
                onPressed: () => context.push(Routes.planEdit),
                icon: const Icon(Icons.edit_outlined),
                label: const Text(S.planEditButton),
              ),
            ),
          ],
        ),
        if (progress.items.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(S.planNoTrackedJars, textAlign: TextAlign.center),
          ),
        if (progress.spending.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(S.planSpendingSection, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final item in progress.spending) _SpendingCard(item: item),
        ],
        if (progress.savings.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(S.planSavingsSection, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final item in progress.savings) _SavingsCard(item: item),
        ],
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.color,
    this.valueKey,
  });

  final String label;
  final String value;
  final bool bold;
  final Color? color;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: JarsColors.of(context).mutedText,
              ),
            ),
          ),
          Text(
            value,
            key: valueKey,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: bold ? FontWeight.bold : FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _SpendingCard extends StatelessWidget {
  const _SpendingCard({required this.item});

  final PlanProgressItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    final remaining = item.remaining ?? 0;
    final over = remaining < 0;
    final percent = item.usedPercent ?? 0;
    final statusColor = planStatusColor(context, item.status);
    return Card(
      key: ValueKey('plan-spending-${item.jarId}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                JarAvatar(icon: item.icon, color: item.color),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(item.jarName, style: theme.textTheme.titleSmall),
                ),
                Text(
                  '${item.percent}%',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.mutedText,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              over
                  ? S.planOver(formatMoney(-remaining))
                  : S.planRemaining(formatMoney(remaining)),
              key: ValueKey('plan-remaining-${item.jarId}'),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: over ? colors.danger : null,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              S.planUsedOf(
                formatMoney(item.used ?? 0),
                formatMoney(item.planned),
                formatPercent(percent),
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.mutedText,
              ),
            ),
            const SizedBox(height: 8),
            PlanProgressBar(
              key: ValueKey('plan-bar-${item.jarId}'),
              percent: percent,
              status: item.status,
            ),
            if (item.status == PlanStatus.warning ||
                item.status == PlanStatus.exceeded)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  item.status == PlanStatus.exceeded
                      ? S.planStatusExceeded
                      : S.planStatusWarning,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: statusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SavingsCard extends StatelessWidget {
  const _SavingsCard({required this.item});

  final PlanProgressItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    return Card(
      key: ValueKey('plan-savings-${item.jarId}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                JarAvatar(icon: item.icon, color: item.color),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(item.jarName, style: theme.textTheme.titleSmall),
                ),
                Text(
                  '${item.percent}%',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.mutedText,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              S.planSavedOf(
                formatMoney(item.saved ?? 0),
                formatMoney(item.planned),
              ),
              key: ValueKey('plan-saved-${item.jarId}'),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            // Neutral colour: saving is never a warning.
            PlanProgressBar(
              key: ValueKey('plan-bar-${item.jarId}'),
              percent: item.savedPercent ?? 0,
              status: PlanStatus.none,
            ),
          ],
        ),
      ),
    );
  }
}
