// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/skins/jars_colors.dart';
import '../../../core/strings.dart';
import '../../../shared/widgets/primary_button.dart';
import '../providers.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/otp_demo_dialog.dart';

/// Step 2 of sign-up: enter the 6-digit OTP, then the account is created and
/// the router moves to Home.
class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key});

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  static const _codeLength = 6;

  final _code = TextEditingController();
  Timer? _timer;
  int _resendIn = 0;
  bool _verifying = false;
  bool _resending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final challenge = ref.read(registrationProvider).challenge;
    if (challenge != null) _startCountdown(challenge.resendAfter.inSeconds);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startCountdown(int seconds) {
    _timer?.cancel();
    setState(() => _resendIn = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() => _resendIn = _resendIn > 0 ? _resendIn - 1 : 0);
      if (_resendIn == 0) timer.cancel();
    });
  }

  Future<void> _verify() async {
    final code = _code.text.trim();
    if (_verifying) return;
    if (code.length != _codeLength) {
      setState(() => _error = S.otpCodeInvalidFormat);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      // On success the session is signed in and the router goes to Home.
      await ref.read(registrationProvider.notifier).verifyAndRegister(code);
    } catch (e) {
      if (mounted) {
        setState(() => _error = S.errorMessage(e));
        _code.clear();
      }
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _resend() async {
    if (_resending || _resendIn > 0) return;
    setState(() {
      _resending = true;
      _error = null;
    });
    try {
      final challenge = await ref.read(registrationProvider.notifier).resend();
      if (!mounted) return;
      _code.clear();
      _startCountdown(challenge.resendAfter.inSeconds);
      await showOtpDelivery(context, challenge);
    } catch (e) {
      if (mounted) setState(() => _error = S.errorMessage(e));
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(registrationProvider).draft;
    final theme = Theme.of(context);
    final jars = JarsColors.of(context);

    if (draft == null) {
      return AuthScaffold(
        title: S.otpTitle,
        errorText: S.otpSessionMissing,
        children: [
          PrimaryButton(
            label: S.otpBackToRegister,
            onPressed: () => context.go(Routes.register),
          ),
        ],
      );
    }

    return AuthScaffold(
      title: S.otpTitle,
      errorText: _error,
      children: [
        Text(
          S.otpInstruction(draft.phone),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: jars.mutedText),
        ),
        const SizedBox(height: 24),
        TextField(
          key: const Key('otp.code'),
          controller: _code,
          autofocus: true,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: _codeLength,
          style: theme.textTheme.headlineSmall?.copyWith(letterSpacing: 12),
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: S.otpField,
            counterText: '',
          ),
          onChanged: (value) {
            if (value.length == _codeLength) _verify();
          },
        ),
        const SizedBox(height: 24),
        PrimaryButton(
          key: const Key('otp.submit'),
          label: S.otpVerifyButton,
          loading: _verifying,
          onPressed: _verify,
        ),
        const SizedBox(height: 8),
        Center(
          child: _resendIn > 0
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    S.otpResendIn(_resendIn),
                    key: const Key('otp.countdown'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: jars.mutedText,
                    ),
                  ),
                )
              : TextButton(
                  key: const Key('otp.resend'),
                  onPressed: (_resending || _verifying) ? null : _resend,
                  child: const Text(S.otpResend),
                ),
        ),
      ],
    );
  }
}
