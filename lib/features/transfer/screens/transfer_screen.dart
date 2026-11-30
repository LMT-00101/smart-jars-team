// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/skins/jars_colors.dart';
import '../../../core/exceptions.dart';
import '../../../core/money_format.dart';
import '../../../core/pay_qr.dart';
import '../../../core/strings.dart';
import '../../../core/validators.dart';
import '../../../data/models/bank.dart';
import '../../../data/models/jar.dart';
import '../../../data/models/linked_bank.dart';
import '../../../data/models/transfer_request.dart';
import '../../../data/providers.dart';
import '../../../shared/widgets/amount_field.dart';
import '../../../shared/widgets/bank_logo.dart';
import '../../../shared/widgets/confirm_sheet.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/snack.dart';
import '../../../shared/widgets/transfer_source_picker.dart';
import '../../auth/providers.dart';
import '../../jars/providers.dart';
import '../../linked_banks/providers.dart';
import '../../linked_banks/widgets/bank_search_list.dart';
import '../providers.dart';

/// "Chuyển tiền": to another Smart Jars user (account number = phone, the
/// name is looked up as soon as 10 digits are typed) or to a bank account,
/// from the wallet, a savings jar or a linked card.
class TransferScreen extends ConsumerWidget {
  const TransferScreen({
    super.key,
    this.initialAccountNo,
    this.initialBankBin,
    this.toBank = false,
  });

  /// Pre-filled recipient (from a scanned QR code or the search).
  final String? initialAccountNo;

  /// Pre-selected receiving bank (from the search); opens the bank tab.
  final String? initialBankBin;
  final bool toBank;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jars = ref.watch(jarsProvider);
    final banks = ref.watch(linkedBanksProvider);

    Widget body;
    if (jars.hasValue && banks.hasValue) {
      body = _TransferForm(
        jars: jars.requireValue,
        banks: banks.requireValue,
        initialAccountNo: initialAccountNo,
        initialBankBin: initialBankBin,
        toBank: toBank || initialBankBin != null,
      );
    } else if (jars.hasError || banks.hasError) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              S.errorMessage(jars.error ?? banks.error!),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                ref.invalidate(jarsProvider);
                ref.invalidate(linkedBanksProvider);
              },
              child: const Text(S.retry),
            ),
          ],
        ),
      );
    } else {
      body = const Center(child: CircularProgressIndicator());
    }
    return Scaffold(
      appBar: AppBar(title: const Text(S.transferTitle)),
      body: body,
    );
  }
}

class _TransferForm extends ConsumerStatefulWidget {
  const _TransferForm({
    required this.jars,
    required this.banks,
    required this.initialAccountNo,
    required this.initialBankBin,
    required this.toBank,
  });

  final List<Jar> jars;
  final List<LinkedBank> banks;
  final String? initialAccountNo;
  final String? initialBankBin;
  final bool toBank;

  @override
  ConsumerState<_TransferForm> createState() => _TransferFormState();
}

class _TransferFormState extends ConsumerState<_TransferForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _account;
  final _bankNumber = TextEditingController();
  final _holder = TextEditingController();
  final _note = TextEditingController();
  late bool _toBank;
  Bank? _bank;
  TransferSource _source = const WalletSource();
  int? _amount;
  bool _busy = false;

  String get _ownAccountNo =>
      ref.read(sessionProvider).profile?.accountNo ?? '';

  @override
  void initState() {
    super.initState();
    _toBank = widget.toBank;
    _account = TextEditingController(text: widget.initialAccountNo ?? '');
    final bin = widget.initialBankBin;
    if (bin != null) {
      ref.read(banksProvider.future).then((list) {
        final bank = list.where((b) => b.bin == bin).firstOrNull;
        if (mounted && _bank == null && bank != null) {
          setState(() => _bank = bank);
        }
      }, onError: (_) {});
    }
  }

  @override
  void dispose() {
    _account.dispose();
    _bankNumber.dispose();
    _holder.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final account = accountFromText(data?.text ?? '');
    if (!mounted) return;
    if (account == null) {
      showSnack(context, S.pasteNotAccount);
      return;
    }
    setState(() => _account.text = account);
  }

  Future<void> _pickBank() async {
    final bank = await showBankPickerSheet(context);
    if (bank != null && mounted) setState(() => _bank = bank);
  }

  String? _validateAccount(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return S.recipientRequired;
    if (Validators.phone(v) != null) return S.phoneInvalid;
    if (v == _ownAccountNo) return S.recipientIsSelf;
    return null;
  }

  String _sourcePhrase() => switch (_source) {
    WalletSource() => S.wallet,
    JarSource(:final jarId) => S.jarPhrase(
      widget.jars.where((j) => j.id == jarId).firstOrNull?.name ?? '',
    ),
    CardSource(:final linkedBankId) =>
      widget.banks.where((b) => b.id == linkedBankId).firstOrNull?.label ?? '',
  };

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final TransferTarget target;
    final String toLabel;
    if (_toBank) {
      final bank = _bank;
      if (bank == null) {
        showSnack(context, S.pickBank);
        return;
      }
      final holder = _holder.text.trim().toUpperCase();
      target = BankTarget(
        bankBin: bank.bin,
        bankShortName: bank.shortName,
        accountNumber: _bankNumber.text,
        holderName: holder,
      );
      toLabel = '$holder (${bank.shortName} – ${_bankNumber.text})';
    } else {
      final accountNo = _account.text;
      final info = ref.read(recipientProvider(accountNo)).value;
      if (info == null) {
        showSnack(context, S.recipientNotReady);
        return;
      }
      target = UserTarget(accountNo);
      toLabel = '${info.displayName} ($accountNo)';
    }

    final amount = _amount!;
    final note = _note.text.trim();
    final message = S.confirmTransferMessage(
      formatMoney(amount),
      _sourcePhrase(),
      toLabel,
    );
    final ok = await showConfirmSheet(
      context,
      title: S.confirmTransferTitle,
      message: note.isEmpty
          ? message
          : '$message\n${S.confirmTransferNote(note)}',
      confirmLabel: S.confirm,
    );
    if (!ok || !mounted) return;

    setState(() => _busy = true);
    try {
      final tx = await ref
          .read(transferRepositoryProvider)
          .transfer(from: _source, to: target, amount: amount, note: note);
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
    final colors = JarsColors.of(context);
    final wallet = ref.watch(sessionProvider).profile?.walletBalance ?? 0;
    final balance = transferSourceBalance(
      _source,
      walletBalance: wallet,
      jars: widget.jars,
    );
    final viaBank = _toBank || _source is CardSource;

    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(S.transferTarget, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(
                value: false,
                icon: Icon(Icons.savings_outlined),
                label: Text(S.targetSmartJars),
              ),
              ButtonSegment(
                value: true,
                icon: Icon(Icons.account_balance_outlined),
                label: Text(S.targetBank),
              ),
            ],
            selected: {_toBank},
            onSelectionChanged: _busy
                ? null
                : (s) => setState(() => _toBank = s.first),
          ),
          const SizedBox(height: 16),
          if (_toBank) ..._bankTargetFields() else ..._userTargetFields(),
          const SizedBox(height: 24),
          TransferSourcePicker(
            jars: widget.jars,
            banks: widget.banks,
            walletBalance: wallet,
            value: _source,
            enabled: !_busy,
            onChanged: (v) {
              if (v != null) setState(() => _source = v);
            },
          ),
          if (_source is CardSource) ...[
            const SizedBox(height: 4),
            Text(
              S.cardSourceHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.mutedText,
              ),
            ),
          ],
          const SizedBox(height: 24),
          AmountField(
            label: S.transferAmount,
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
              labelText: S.transferNote,
              hintText: S.noteHint,
            ),
          ),
          if (viaBank) ...[
            const SizedBox(height: 4),
            Text(
              S.bankLimitHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.mutedText,
              ),
            ),
          ],
          const SizedBox(height: 24),
          PrimaryButton(label: S.confirm, onPressed: _submit, loading: _busy),
        ],
      ),
    );
  }

  List<Widget> _userTargetFields() => [
    TextFormField(
      controller: _account,
      enabled: !_busy,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(10),
      ],
      decoration: InputDecoration(
        labelText: S.recipientAccount,
        helperText: S.recipientAccountHint,
        suffixIcon: TextButton.icon(
          onPressed: _busy ? null : _paste,
          icon: const Icon(Icons.content_paste),
          label: const Text(S.paste),
        ),
      ),
      onChanged: (_) => setState(() {}),
      validator: _validateAccount,
    ),
    const SizedBox(height: 8),
    _RecipientStatus(accountNo: _account.text, ownAccountNo: _ownAccountNo),
  ];

  List<Widget> _bankTargetFields() {
    final bank = _bank;
    return [
      Card(
        child: ListTile(
          leading: bank == null
              ? const CircleAvatar(child: Icon(Icons.account_balance))
              : BankLogo(url: bank.logo),
          title: Text(bank?.shortName ?? S.pickBank),
          subtitle: bank == null
              ? const Text(S.receiverBank)
              : Text(bank.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: const Icon(Icons.chevron_right),
          onTap: _busy ? null : _pickBank,
        ),
      ),
      const SizedBox(height: 16),
      TextFormField(
        controller: _bankNumber,
        enabled: !_busy,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(19),
        ],
        decoration: const InputDecoration(labelText: S.receiverAccountNumber),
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
    ];
  }
}

/// Name of the recipient once 10 digits are typed (or why there is none).
class _RecipientStatus extends ConsumerWidget {
  const _RecipientStatus({required this.accountNo, required this.ownAccountNo});

  final String accountNo;
  final String ownAccountNo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (accountNo.length < 10) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final danger = JarsColors.of(context).danger;
    Widget error(String text) => Text(
      text,
      key: const ValueKey('recipient-error'),
      style: theme.textTheme.bodyMedium?.copyWith(color: danger),
    );

    if (Validators.phone(accountNo) != null) return error(S.phoneInvalid);
    if (accountNo == ownAccountNo) return error(S.recipientIsSelf);

    return ref
        .watch(recipientProvider(accountNo))
        .when(
          data: (info) => Card(
            child: ListTile(
              leading: CircleAvatar(
                child: Text(
                  info.displayName.isEmpty
                      ? '?'
                      : info.displayName.characters.first.toUpperCase(),
                ),
              ),
              title: Text(info.displayName),
              subtitle: Text('${S.recipientName} · ${info.accountNo}'),
            ),
          ),
          error: (e, _) => error(
            e is AppException && e.code == 'account_not_found'
                ? S.recipientNotFound
                : S.errorMessage(e),
          ),
          loading: () => Row(
            children: [
              const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 8),
              Text(S.recipientLookingUp, style: theme.textTheme.bodyMedium),
            ],
          ),
        );
  }
}
