// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/skins/jars_colors.dart';
import '../../../core/carriers.dart';
import '../../../core/money_format.dart';
import '../../../core/pay_qr.dart';
import '../../../core/strings.dart';
import '../../../core/validators.dart';
import '../../../data/models/jar.dart';
import '../../../data/models/transfer_endpoint.dart';
import '../../../data/providers.dart';
import '../../../shared/widgets/confirm_sheet.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/snack.dart';
import '../../../shared/widgets/source_picker.dart';
import '../../auth/providers.dart';
import '../../jars/providers.dart';

/// "Nạp tiền điện thoại": any 10-digit number (default: mine), carrier shown
/// from the prefix, fixed face values, paid from the wallet or a jar.
class PhoneTopupScreen extends ConsumerWidget {
  const PhoneTopupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jars = ref.watch(jarsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(S.phoneTopupTitle)),
      body: jars.when(
        data: (list) => _PhoneTopupForm(jars: list),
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

class _PhoneTopupForm extends ConsumerStatefulWidget {
  const _PhoneTopupForm({required this.jars});

  final List<Jar> jars;

  @override
  ConsumerState<_PhoneTopupForm> createState() => _PhoneTopupFormState();
}

class _PhoneTopupFormState extends ConsumerState<_PhoneTopupForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _phone;
  TransferEndpoint _source = const WalletEndpoint();
  int? _amount;
  bool _amountMissing = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _phone = TextEditingController(
      text: ref.read(sessionProvider).profile?.accountNo ?? '',
    );
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  String? _validatePhone(String? value) {
    final v = value ?? '';
    final error = Validators.phone(v);
    if (error != null) return error;
    return carrierOf(v) == null ? S.carrierUnsupported : null;
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final number = accountFromText(data?.text ?? '');
    if (!mounted) return;
    if (number == null) {
      showSnack(context, S.pasteNotAccount);
      return;
    }
    setState(() => _phone.text = number);
  }

  String _sourcePhrase() => switch (_source) {
    WalletEndpoint() => S.wallet,
    JarEndpoint(:final jarId) => S.jarPhrase(
      widget.jars.where((j) => j.id == jarId).firstOrNull?.name ?? '',
    ),
  };

  Future<void> _submit() async {
    final valid = _formKey.currentState!.validate();
    setState(() => _amountMissing = _amount == null);
    final amount = _amount;
    if (!valid || amount == null) return;
    final phone = _phone.text;
    final carrier = carrierOf(phone)!;

    final ok = await showConfirmSheet(
      context,
      title: S.confirmPhoneTopupTitle,
      message: S.confirmPhoneTopup(
        formatMoney(amount),
        phone,
        carrier,
        _sourcePhrase(),
      ),
      confirmLabel: S.confirm,
    );
    if (!ok || !mounted) return;

    setState(() => _busy = true);
    try {
      final tx = await ref
          .read(phoneTopupRepositoryProvider)
          .topup(phone: phone, amount: amount, from: _source);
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
    final carrier = carrierOf(_phone.text);
    final balance = endpointBalance(
      _source,
      walletBalance: wallet,
      jars: widget.jars,
    );

    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _phone,
              enabled: !_busy,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(10),
              ],
              decoration: InputDecoration(
                labelText: S.phoneToTopup,
                suffixIcon: TextButton.icon(
                  onPressed: _busy ? null : _paste,
                  icon: const Icon(Icons.content_paste),
                  label: const Text(S.paste),
                ),
              ),
              onChanged: (_) => setState(() {}),
              validator: _validatePhone,
            ),
            const SizedBox(height: 8),
            if (_phone.text.length >= 3)
              Row(
                key: const ValueKey('carrier-line'),
                children: [
                  Icon(
                    carrier == null ? Icons.error_outline : Icons.sim_card,
                    size: 18,
                    color: carrier == null
                        ? colors.danger
                        : theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    carrier == null
                        ? S.carrierUnsupported
                        : '${S.carrierLabel}: $carrier',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: carrier == null ? colors.danger : null,
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 24),
            Text(S.topupFaceValue, style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final value in topupAmounts)
                  ChoiceChip(
                    label: Text(formatMoney(value)),
                    selected: _amount == value,
                    onSelected: _busy
                        ? null
                        : (selected) => setState(() {
                            _amount = selected ? value : null;
                            _amountMissing = false;
                          }),
                  ),
              ],
            ),
            if (_amountMissing)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  S.pickFaceValue,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            const SizedBox(height: 24),
            SourcePicker(
              label: S.payFrom,
              jars: widget.jars,
              walletBalance: wallet,
              value: _source,
              onChanged: (v) {
                if (v != null) setState(() => _source = v);
              },
              validator: (_) {
                final amount = _amount;
                if (amount == null || balance == null) return null;
                return amount > balance ? S.amountOverBalance : null;
              },
            ),
            const SizedBox(height: 12),
            Text(
              S.mockCarrierNote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.mutedText,
              ),
            ),
            const SizedBox(height: 24),
            PrimaryButton(label: S.confirm, onPressed: _submit, loading: _busy),
          ],
        ),
      ),
    );
  }
}
