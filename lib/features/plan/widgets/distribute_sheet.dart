// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/skins/jars_colors.dart';
import '../../../core/money_format.dart';
import '../../../core/plan_math.dart';
import '../../../core/strings.dart';
import '../../../data/providers.dart';
import '../../../shared/widgets/amount_field.dart';
import '../../../shared/widgets/jar_avatar.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../auth/providers.dart';
import '../../jars/providers.dart';
import '../providers.dart';

/// "Chia tiền vào hũ": amount (pre-filled with the expected income), the
/// wallet balance, a preview of what every jar gets, then confirm.
Future<void> showDistributeSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => const DistributeSheet(),
    );

class DistributeSheet extends ConsumerStatefulWidget {
  const DistributeSheet({super.key});

  @override
  ConsumerState<DistributeSheet> createState() => _DistributeSheetState();
}

class _DistributeSheetState extends ConsumerState<DistributeSheet> {
  int? _amount;
  bool _amountInitialised = false;
  bool _busy = false;
  String? _error;

  Future<void> _confirm() async {
    final amount = _amount;
    if (amount == null || amount <= 0 || _busy) return;
    final router = GoRouter.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref.read(planRepositoryProvider).distribute(amount);
      await reloadBalances(ref);
      if (!mounted) return;
      navigator.pop();
      router.push(Routes.planResult, extra: result);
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
    final plan = ref.watch(planProvider);
    final wallet = ref.watch(sessionProvider).profile?.walletBalance ?? 0;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: plan.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => Padding(
              padding: const EdgeInsets.all(16),
              child: Text(S.errorMessage(e), textAlign: TextAlign.center),
            ),
            data: (p) {
              if (!_amountInitialised) {
                _amountInitialised = true;
                _amount = p.income;
              }
              final jars = [
                for (var i = 0; i < p.items.length; i++)
                  PlanJar(
                    id: p.items[i].jarId,
                    name: p.items[i].jarName,
                    order: i,
                  ),
              ];
              final percents = {for (final i in p.items) i.jarId: i.percent};
              final amount = _amount ?? 0;
              final shares = amount > 0
                  ? expectedAmounts(amount, jars, percents)
                  : const <String, int>{};
              final receivers = [
                for (final i in p.items)
                  if ((shares[i.jarId] ?? 0) > 0) i,
              ];
              final over = amount > wallet;
              final canConfirm =
                  amount > 0 && !over && !_busy && p.percentTotal == 100;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(S.distributeTitle, style: theme.textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          S.distributeWalletBalance,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.mutedText,
                          ),
                        ),
                      ),
                      Text(
                        formatMoney(wallet),
                        key: const ValueKey('distribute-wallet'),
                        style: theme.textTheme.titleSmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AmountField(
                    label: S.distributeAmountLabel,
                    initialValue: p.income,
                    enabled: !_busy,
                    onChanged: (v) => setState(() => _amount = v),
                  ),
                  if (over)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        S.distributeOverWallet,
                        key: const ValueKey('distribute-over'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.danger,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Text(S.distributePreview, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  if (receivers.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        S.distributeNeedAmount,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.mutedText,
                        ),
                      ),
                    )
                  else
                    for (final item in receivers)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            JarAvatar(icon: item.icon, color: item.color),
                            const SizedBox(width: 10),
                            Expanded(child: Text(item.jarName)),
                            Text(
                              formatMoney(shares[item.jarId]!),
                              key: ValueKey('distribute-share-${item.jarId}'),
                              style: theme.textTheme.titleSmall,
                            ),
                          ],
                        ),
                      ),
                  if (receivers.isNotEmpty) ...[
                    const Divider(),
                    Row(
                      children: [
                        Expanded(
                          child: Text(S.distributeTotal(receivers.length)),
                        ),
                        Text(
                          formatMoney(
                            receivers.fold<int>(
                              0,
                              (s, i) => s + shares[i.jarId]!,
                            ),
                          ),
                          key: const ValueKey('distribute-total'),
                          style: theme.textTheme.titleSmall,
                        ),
                      ],
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: S.distributeConfirm,
                    onPressed: canConfirm ? _confirm : null,
                    loading: _busy,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
