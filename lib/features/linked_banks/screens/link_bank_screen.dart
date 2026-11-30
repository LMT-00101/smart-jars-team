// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/strings.dart';
import '../../../core/validators.dart';
import '../../../data/models/bank.dart';
import '../../../shared/widgets/bank_logo.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/snack.dart';
import '../../auth/providers.dart';
import '../providers.dart';
import '../widgets/bank_search_list.dart';

/// Link a new card / account: search the VietQR bank list, pick a bank, then
/// enter the account number and holder name. Pops with the new linked bank.
class LinkBankScreen extends ConsumerStatefulWidget {
  const LinkBankScreen({super.key});

  @override
  ConsumerState<LinkBankScreen> createState() => _LinkBankScreenState();
}

class _LinkBankScreenState extends ConsumerState<LinkBankScreen> {
  Bank? _bank;

  @override
  Widget build(BuildContext context) {
    final bank = _bank;
    return Scaffold(
      appBar: AppBar(title: const Text(S.linkBankTitle)),
      body: bank == null
          ? BankSearchList(onPicked: (b) => setState(() => _bank = b))
          : _LinkForm(
              bank: bank,
              onChangeBank: () => setState(() => _bank = null),
            ),
    );
  }
}

class _LinkForm extends ConsumerStatefulWidget {
  const _LinkForm({required this.bank, required this.onChangeBank});

  final Bank bank;
  final VoidCallback onChangeBank;

  @override
  ConsumerState<_LinkForm> createState() => _LinkFormState();
}

class _LinkFormState extends ConsumerState<_LinkForm> {
  final _formKey = GlobalKey<FormState>();
  final _number = TextEditingController();
  late final TextEditingController _holder;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final name = ref.read(sessionProvider).profile?.displayName ?? '';
    _holder = TextEditingController(text: name.toUpperCase());
  }

  @override
  void dispose() {
    _number.dispose();
    _holder.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final linked = await ref
          .read(linkedBanksProvider.notifier)
          .link(
            bank: widget.bank,
            accountNumber: _number.text,
            holderName: _holder.text,
          );
      if (!mounted) return;
      showSnack(context, S.bankLinked);
      Navigator.of(context).pop(linked);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, S.errorMessage(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bank = widget.bank;
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: BankLogo(url: bank.logo),
              title: Text(bank.shortName),
              subtitle: Text(bank.name),
              trailing: TextButton(
                onPressed: _busy ? null : widget.onChangeBank,
                child: const Text(S.changeBank),
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _number,
            enabled: !_busy,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(19),
            ],
            decoration: const InputDecoration(
              labelText: S.accountNumber,
              helperText: S.accountNumberHint,
            ),
            validator: Validators.bankAccountNumber,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _holder,
            enabled: !_busy,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: S.holderName),
            validator: Validators.holderName,
          ),
          const SizedBox(height: 24),
          PrimaryButton(label: S.linkBank, onPressed: _submit, loading: _busy),
        ],
      ),
    );
  }
}
