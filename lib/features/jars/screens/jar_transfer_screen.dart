// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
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
import '../../auth/providers.dart';
import '../providers.dart';

/// "Chuyển hũ": move money between the wallet and jars.
class JarTransferScreen extends ConsumerWidget {
  const JarTransferScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jars = ref.watch(jarsProvider);
    final wallet = ref.watch(sessionProvider).profile?.walletBalance ?? 0;
    return Scaffold(
      appBar: AppBar(title: const Text(S.jarTransferTitle)),
      body: jars.when(
        data: (list) => _JarTransferForm(jars: list, walletBalance: wallet),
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

class _JarTransferForm extends ConsumerStatefulWidget {
  const _JarTransferForm({required this.jars, required this.walletBalance});

  final List<Jar> jars;
  final int walletBalance;

  @override
  ConsumerState<_JarTransferForm> createState() => _JarTransferFormState();
}

class _JarTransferFormState extends ConsumerState<_JarTransferForm> {
  final _formKey = GlobalKey<FormState>();
  final _note = TextEditingController();
  TransferEndpoint? _from = const WalletEndpoint();
  TransferEndpoint? _to;
  int? _amount;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final first = widget.jars.firstOrNull;
    if (first != null) _to = JarEndpoint(first.id);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  int? get _sourceBalance => _from == null
      ? null
      : endpointBalance(
          _from!,
          walletBalance: widget.walletBalance,
          jars: widget.jars,
        );

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final tx = await ref
          .read(jarRepositoryProvider)
          .transfer(from: _from!, to: _to!, amount: _amount!, note: _note.text);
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
    final balance = _sourceBalance;
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SourcePicker(
            label: S.transferFrom,
            jars: widget.jars,
            walletBalance: widget.walletBalance,
            value: _from,
            onChanged: (v) => setState(() {
              _from = v;
              if (_to == v) _to = null;
            }),
            validator: (v) => v == null ? S.pickSource : null,
          ),
          const SizedBox(height: 16),
          SourcePicker(
            label: S.transferTo,
            hint: S.pickTarget,
            jars: widget.jars,
            walletBalance: widget.walletBalance,
            value: _to,
            onChanged: (v) => setState(() {
              _to = v;
              if (_from == v) _from = null;
            }),
            validator: (v) => v == null ? S.pickTarget : null,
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
            label: S.confirmJarTransfer,
            onPressed: _submit,
            loading: _busy,
          ),
        ],
      ),
    );
  }
}
