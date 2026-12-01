// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/skins/jars_colors.dart';
import '../../../core/money_format.dart';
import '../../../core/strings.dart';
import '../../../core/validators.dart';
import '../../../data/models/jar.dart';
import '../../../data/models/transfer_endpoint.dart';
import '../../../data/providers.dart';
import '../../../shared/widgets/amount_field.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/source_picker.dart';
import '../../auth/providers.dart';
import '../providers.dart';

/// Tab "Chuyển tiền" of the jar sheet: put money into the jar ("Nạp vào hũ")
/// or take it out ("Rút ra"), from / to the wallet or another jar. Uses the
/// same `POST /jars/transfers` as the "Chuyển hũ" screen.
class JarMoveTab extends ConsumerStatefulWidget {
  const JarMoveTab({super.key, required this.jar, required this.onDone});

  final Jar jar;

  /// Called with the message to show once the money moved.
  final ValueChanged<String> onDone;

  @override
  ConsumerState<JarMoveTab> createState() => _JarMoveTabState();
}

class _JarMoveTabState extends ConsumerState<JarMoveTab> {
  final _formKey = GlobalKey<FormState>();
  bool _moveIn = true;
  TransferEndpoint? _other = const WalletEndpoint();
  int? _amount;

  /// Pre-filled amount of the field ("Tất cả"); the key rebuilds the field.
  int? _initial;
  int _fieldKey = 0;
  bool _busy = false;
  String? _error;

  List<Jar> get _jars => ref.read(jarsProvider).value ?? const [];

  int get _wallet => ref.read(sessionProvider).profile?.walletBalance ?? 0;

  int get _jarBalance =>
      _jars
          .where((j) => j.id == widget.jar.id)
          .map((j) => j.balance)
          .firstOrNull ??
      widget.jar.balance;

  /// Balance of whoever gives the money.
  int? get _sourceBalance {
    if (_moveIn) {
      final other = _other;
      return other == null
          ? null
          : endpointBalance(other, walletBalance: _wallet, jars: _jars);
    }
    return _jarBalance;
  }

  void _fillAll() {
    final balance = _sourceBalance ?? 0;
    setState(() {
      _initial = balance;
      _amount = balance;
      _fieldKey++;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final other = _other;
    final amount = _amount;
    if (other == null || amount == null) return;
    final mine = JarEndpoint(widget.jar.id);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(jarRepositoryProvider)
          .transfer(
            from: _moveIn ? other : mine,
            to: _moveIn ? mine : other,
            amount: amount,
          );
      await reloadBalances(ref);
      if (mounted) widget.onDone(S.movedDone(formatMoney(amount)));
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
    // Rebuild when balances change (after a reload).
    ref.watch(jarsProvider);
    ref.watch(sessionProvider);
    final others = _jars.where((j) => j.id != widget.jar.id).toList();
    final balance = _sourceBalance;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<bool>(
            key: const ValueKey('move-direction'),
            segments: const [
              ButtonSegment(value: true, label: Text(S.moveIn)),
              ButtonSegment(value: false, label: Text(S.moveOut)),
            ],
            selected: {_moveIn},
            onSelectionChanged: _busy
                ? null
                : (v) => setState(() {
                    _moveIn = v.first;
                    _error = null;
                    _initial = null;
                    _amount = null;
                    _fieldKey++;
                  }),
          ),
          const SizedBox(height: 16),
          SourcePicker(
            key: ValueKey('move-other-$_moveIn'),
            label: _moveIn ? S.moveFromLabel : S.moveToLabel,
            jars: others,
            walletBalance: _wallet,
            value: _other,
            onChanged: (v) => setState(() {
              _other = v;
              _error = null;
            }),
            validator: (v) => v == null ? S.pickSource : null,
          ),
          const SizedBox(height: 16),
          AmountField(
            key: ValueKey('move-amount-$_fieldKey'),
            enabled: !_busy,
            initialValue: _initial,
            onChanged: (v) => _amount = v,
            helperText: balance == null
                ? null
                : S.availableBalance(formatMoney(balance)),
            validator: (v) => Validators.amount(v, max: balance),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: const ValueKey('move-all'),
              onPressed: _busy || (balance ?? 0) <= 0 ? null : _fillAll,
              child: const Text(S.allAmount),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: theme.textTheme.bodyMedium?.copyWith(color: colors.danger),
            ),
          ],
          const SizedBox(height: 8),
          PrimaryButton(
            label: S.moveButton,
            onPressed: _submit,
            loading: _busy,
          ),
        ],
      ),
    );
  }
}
