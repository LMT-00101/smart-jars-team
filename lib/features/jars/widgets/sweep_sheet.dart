// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/skins/jars_colors.dart';
import '../../../core/money_format.dart';
import '../../../core/strings.dart';
import '../../../data/models/jar.dart';
import '../../../data/providers.dart';
import '../../../shared/widgets/confirm_sheet.dart';
import '../../../shared/widgets/jar_avatar.dart';
import '../../../shared/widgets/primary_button.dart';
import '../providers.dart';

/// Opens "Gom tiền về Ví". Resolves to the message to show after closing, or
/// null when dismissed.
Future<String?> showSweepSheet(BuildContext context) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => const SweepSheet(),
    );

/// Pick the jars whose whole balance goes back to the wallet. Every jar with
/// money (savings jars too) starts ticked; empty jars are dimmed and cannot
/// be picked.
class SweepSheet extends ConsumerStatefulWidget {
  const SweepSheet({super.key});

  @override
  ConsumerState<SweepSheet> createState() => _SweepSheetState();
}

class _SweepSheetState extends ConsumerState<SweepSheet> {
  late final Set<String> _selected;
  bool _busy = false;
  String? _error;

  List<Jar> get _jars => ref.read(jarsProvider).value ?? const [];

  @override
  void initState() {
    super.initState();
    _selected = {
      for (final j in ref.read(jarsProvider).value ?? const <Jar>[])
        if (j.balance > 0) j.id,
    };
  }

  List<Jar> get _picked => [
    for (final j in _jars)
      if (_selected.contains(j.id) && j.balance > 0) j,
  ];

  Future<void> _submit() async {
    final picked = _picked;
    if (picked.isEmpty) return;
    final total = picked.fold<int>(0, (sum, j) => sum + j.balance);
    final ok = await showConfirmSheet(
      context,
      title: S.sweepTitle,
      message: S.sweepConfirm(picked.length, formatMoney(total)),
      confirmLabel: S.sweepTitle,
    );
    if (!ok || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await ref.read(jarRepositoryProvider).sweep([
        for (final j in picked) j.id,
      ]);
      await reloadBalances(ref);
      if (mounted) {
        Navigator.of(context)
            .pop(S.sweepDone(formatMoney(result.total), result.items.length));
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
    final jars = _jars;
    final picked = _picked;
    final total = picked.fold<int>(0, (sum, j) => sum + j.balance);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(S.sweepTitle, style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                S.sweepHint,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.mutedText,
                ),
              ),
              const SizedBox(height: 8),
              for (final jar in jars)
                Opacity(
                  opacity: jar.balance > 0 ? 1 : 0.45,
                  child: CheckboxListTile(
                    key: ValueKey('sweep-${jar.id}'),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.trailing,
                    secondary: JarAvatar(icon: jar.icon, color: jar.color),
                    title: Text(jar.name),
                    subtitle: Text(formatMoney(jar.balance)),
                    value: _selected.contains(jar.id) && jar.balance > 0,
                    onChanged: _busy || jar.balance <= 0
                        ? null
                        : (v) => setState(() {
                            if (v ?? false) {
                              _selected.add(jar.id);
                            } else {
                              _selected.remove(jar.id);
                            }
                          }),
                  ),
                ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  S.sweepToWallet(formatMoney(total)),
                  key: const ValueKey('sweep-total'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (_error != null) ...[
                Text(
                  _error!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.danger,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              PrimaryButton(
                key: const ValueKey('sweep-submit'),
                label: S.sweepButton(picked.length),
                onPressed: picked.isEmpty ? null : _submit,
                loading: _busy,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
