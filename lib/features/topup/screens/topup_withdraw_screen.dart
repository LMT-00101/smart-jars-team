// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/skins/jars_colors.dart';
import '../../../core/money_format.dart';
import '../../../core/strings.dart';
import '../../../core/validators.dart';
import '../../../data/models/jar.dart';
import '../../../data/models/linked_bank.dart';
import '../../../data/models/transfer_endpoint.dart';
import '../../../data/providers.dart';
import '../../../shared/widgets/amount_field.dart';
import '../../../shared/widgets/confirm_sheet.dart';
import '../../../shared/widgets/linked_bank_picker.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/snack.dart';
import '../../../shared/widgets/source_picker.dart';
import '../../auth/providers.dart';
import '../../jars/providers.dart';
import '../../linked_banks/providers.dart';

/// "Nạp/Rút tiền": two tabs. Top-up: linked bank → wallet ("Ứng dụng") or a
/// jar. Withdraw: wallet or a savings jar → linked bank.
class TopupWithdrawScreen extends ConsumerWidget {
  const TopupWithdrawScreen({super.key, this.initialTab = 0});

  /// 0 = Nạp tiền, 1 = Rút tiền.
  final int initialTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jars = ref.watch(jarsProvider);
    final banks = ref.watch(linkedBanksProvider);
    final wallet = ref.watch(sessionProvider).profile?.walletBalance ?? 0;

    Widget body;
    if (jars.hasValue && banks.hasValue) {
      body = TabBarView(
        children: [
          _BankMoneyForm(
            mode: _Mode.topup,
            jars: jars.requireValue,
            banks: banks.requireValue,
            walletBalance: wallet,
          ),
          _BankMoneyForm(
            mode: _Mode.withdraw,
            jars: jars.requireValue,
            banks: banks.requireValue,
            walletBalance: wallet,
          ),
        ],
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

    return DefaultTabController(
      length: 2,
      initialIndex: initialTab.clamp(0, 1),
      child: Scaffold(
        appBar: AppBar(
          title: const Text(S.topupWithdrawTitle),
          bottom: const TabBar(
            tabs: [
              Tab(text: S.topupTab),
              Tab(text: S.withdrawTab),
            ],
          ),
        ),
        body: body,
      ),
    );
  }
}

enum _Mode { topup, withdraw }

class _BankMoneyForm extends ConsumerStatefulWidget {
  const _BankMoneyForm({
    required this.mode,
    required this.jars,
    required this.banks,
    required this.walletBalance,
  });

  final _Mode mode;
  final List<Jar> jars;
  final List<LinkedBank> banks;
  final int walletBalance;

  @override
  ConsumerState<_BankMoneyForm> createState() => _BankMoneyFormState();
}

class _BankMoneyFormState extends ConsumerState<_BankMoneyForm>
    with AutomaticKeepAliveClientMixin {
  final _formKey = GlobalKey<FormState>();
  bool _useWallet = true;
  String? _jarId;
  String? _bankId;
  int? _amount;
  bool _busy = false;

  bool get _isTopup => widget.mode == _Mode.topup;

  /// Jars offered: any jar to top up, only savings jars to withdraw from.
  List<Jar> get _jars =>
      _isTopup ? widget.jars : widget.jars.where((j) => j.isSavings).toList();

  Jar? get _selectedJar => _jars.where((j) => j.id == _jarId).firstOrNull;

  TransferEndpoint? get _endpoint {
    if (_useWallet) return const WalletEndpoint();
    final jar = _selectedJar;
    return jar == null ? null : JarEndpoint(jar.id);
  }

  /// Balance of the withdrawal source (null when not chosen yet).
  int? get _sourceBalance =>
      _useWallet ? widget.walletBalance : _selectedJar?.balance;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _bankId = widget.banks.firstOrNull?.id;
    _jarId = _jars.firstOrNull?.id;
  }

  @override
  void didUpdateWidget(covariant _BankMoneyForm old) {
    super.didUpdateWidget(old);
    if (!widget.banks.any((b) => b.id == _bankId)) {
      _bankId = widget.banks.firstOrNull?.id;
    }
  }

  Future<void> _linkNew() async {
    final linked = await context.push<LinkedBank>(Routes.linkBank);
    if (linked != null && mounted) setState(() => _bankId = linked.id);
  }

  String _endpointPhrase() =>
      _useWallet ? S.wallet : S.jarPhrase(_selectedJar?.name ?? '');

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final endpoint = _endpoint;
    final bank = widget.banks.where((b) => b.id == _bankId).firstOrNull;
    // Pickers without options (no jar / no linked bank) have no validator.
    if (endpoint == null || bank == null) {
      showSnack(context, endpoint == null ? S.pickJar : S.pickLinkedBank);
      return;
    }
    final amount = _amount!;
    final money = formatMoney(amount);
    final ok = await showConfirmSheet(
      context,
      title: _isTopup ? S.confirmTopupTitle : S.confirmWithdrawTitle,
      message: _isTopup
          ? S.confirmTopupMessage(money, _endpointPhrase(), bank.label)
          : S.confirmWithdrawMessage(money, _endpointPhrase(), bank.label),
      confirmLabel: S.confirm,
    );
    if (!ok || !mounted) return;

    setState(() => _busy = true);
    final repo = ref.read(bankTransferRepositoryProvider);
    try {
      final tx = _isTopup
          ? await repo.topup(
              linkedBankId: bank.id,
              to: endpoint,
              amount: amount,
            )
          : await repo.withdraw(
              from: endpoint,
              linkedBankId: bank.id,
              amount: amount,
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
    super.build(context);
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    final jars = _jars;
    final balance = _sourceBalance;

    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            _isTopup ? S.topupInto : S.withdrawFrom,
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(
                value: true,
                icon: const Icon(Icons.account_balance_wallet_outlined),
                label: Text(S.destApp),
              ),
              ButtonSegment(
                value: false,
                icon: const Icon(Icons.savings_outlined),
                label: Text(_isTopup ? S.destJar : S.destSavingsJar),
              ),
            ],
            selected: {_useWallet},
            onSelectionChanged: _busy
                ? null
                : (s) => setState(() => _useWallet = s.first),
          ),
          const SizedBox(height: 12),
          if (_useWallet)
            Text(
              '${S.walletBalance}: ${formatMoney(widget.walletBalance)}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.mutedText,
              ),
            )
          else if (jars.isEmpty)
            Text(
              _isTopup ? S.jarsEmpty : S.noSavingsJar,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.mutedText,
              ),
            )
          else
            SourcePicker(
              label: _isTopup ? S.destJar : S.destSavingsJar,
              hint: S.pickJar,
              jars: jars,
              walletBalance: widget.walletBalance,
              includeWallet: false,
              value: _jarId == null ? null : JarEndpoint(_jarId!),
              onChanged: (v) =>
                  setState(() => _jarId = v is JarEndpoint ? v.jarId : null),
              validator: (v) => v == null ? S.pickJar : null,
            ),
          const SizedBox(height: 24),
          Text(
            _isTopup ? S.topupAmount : S.withdrawAmount,
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          AmountField(
            enabled: !_busy,
            onChanged: (v) => _amount = v,
            helperText: _isTopup || balance == null
                ? null
                : S.availableBalance(formatMoney(balance)),
            validator: (v) =>
                Validators.amount(v, max: _isTopup ? null : balance),
          ),
          const SizedBox(height: 24),
          LinkedBankPicker(
            label: _isTopup ? S.topupFrom : S.withdrawTo,
            banks: widget.banks,
            value: _bankId,
            enabled: !_busy,
            onChanged: (v) => setState(() => _bankId = v),
            onLinkNew: _linkNew,
          ),
          const SizedBox(height: 12),
          Text(
            S.bankLimitHint,
            style: theme.textTheme.bodySmall?.copyWith(color: colors.mutedText),
          ),
          const SizedBox(height: 24),
          PrimaryButton(label: S.confirm, onPressed: _submit, loading: _busy),
        ],
      ),
    );
  }
}
