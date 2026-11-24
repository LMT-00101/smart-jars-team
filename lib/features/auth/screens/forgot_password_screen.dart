// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/exceptions.dart';
import '../../../core/strings.dart';
import '../../../core/validators.dart';
import '../../../data/models/otp_challenge.dart';
import '../../../data/providers.dart';
import '../../../shared/widgets/primary_button.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/otp_demo_dialog.dart';
import '../widgets/password_field.dart';

/// "Quên mật khẩu": phone → SMS code (simulated: shown in the demo dialog) →
/// code + new password → back to sign-in. The server answers the same way for
/// unknown numbers. Fields live in a Column (AuthScaffold scrolls), never a
/// lazy ListView, so every field is validated.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialPhone});

  final String? initialPhone;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _phoneForm = GlobalKey<FormState>();
  final _resetForm = GlobalKey<FormState>();
  late final TextEditingController _phone;
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  /// Phone the code was requested for; null while on the first step.
  String? _codePhone;
  bool _busy = false;
  String? _error;
  Timer? _timer;
  int _resendIn = 0;

  @override
  void initState() {
    super.initState();
    final phone = widget.initialPhone ?? '';
    _phone = TextEditingController(
      text: Validators.phone(phone) == null ? phone : '',
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _startCountdown(int seconds) {
    _timer?.cancel();
    setState(() => _resendIn = seconds);
    if (seconds <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      setState(() => _resendIn = _resendIn > 0 ? _resendIn - 1 : 0);
      if (_resendIn == 0) timer.cancel();
    });
  }

  String _message(Object error) {
    if (error is ApiException && error.code == 'rate_limited') {
      final wait = error.retryAfter;
      if (wait != null) {
        return '${S.errorMessage(error)} ${S.retryAfterSeconds(wait.inSeconds)}';
      }
    }
    return S.errorMessage(error);
  }

  /// Requests a code for [phone]; on success moves to (or stays on) step 2.
  Future<void> _requestCode(String phone) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final OtpChallenge challenge = await ref
          .read(otpRepositoryProvider)
          .requestPasswordReset(phone);
      if (!mounted) return;
      // Stop the button spinner before the dialog opens on top of it.
      setState(() {
        _codePhone = phone;
        _busy = false;
      });
      _startCountdown(challenge.resendAfter.inSeconds);
      if (challenge.demoCode != null) {
        await showDialog<void>(
          context: context,
          builder: (context) => OtpDemoDialog(code: challenge.demoCode!),
        );
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text(S.resetCodeSentGeneric)));
      }
    } catch (e) {
      if (!mounted) return;
      if (e is ApiException && e.retryAfter != null) {
        _startCountdown(e.retryAfter!.inSeconds);
      }
      setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitPhone() async {
    if (!_phoneForm.currentState!.validate()) return;
    await _requestCode(_phone.text.trim());
  }

  Future<void> _resend() async {
    final phone = _codePhone;
    if (phone == null || _busy || _resendIn > 0) return;
    await _requestCode(phone);
  }

  Future<void> _reset() async {
    final phone = _codePhone;
    if (phone == null || !_resetForm.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(otpRepositoryProvider)
          .resetPassword(
            phone: phone,
            otp: _code.text.trim(),
            newPassword: _password.text,
          );
      if (!mounted) return;
      // The messenger outlives this screen.
      final messenger = ScaffoldMessenger.of(context);
      context.go(Routes.login);
      messenger.showSnackBar(
        const SnackBar(content: Text(S.passwordResetDone)),
      );
    } catch (e) {
      if (mounted) setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final codePhone = _codePhone;
    return AuthScaffold(
      title: S.forgotPasswordTitle,
      errorText: _error,
      children: codePhone == null ? _phoneStep() : _resetStep(codePhone),
    );
  }

  List<Widget> _phoneStep() => [
    const Text(S.forgotPasswordIntro, textAlign: TextAlign.center),
    const SizedBox(height: 16),
    Form(
      key: _phoneForm,
      child: TextFormField(
        key: const Key('forgot.phone'),
        controller: _phone,
        enabled: !_busy,
        keyboardType: TextInputType.phone,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(10),
        ],
        validator: Validators.phone,
        decoration: const InputDecoration(
          labelText: S.fieldPhone,
          prefixIcon: Icon(Icons.phone_outlined),
        ),
        onFieldSubmitted: (_) => _submitPhone(),
      ),
    ),
    const SizedBox(height: 24),
    PrimaryButton(
      key: const Key('forgot.send'),
      label: _resendIn > 0 ? S.otpResendIn(_resendIn) : S.sendResetCode,
      loading: _busy,
      onPressed: _resendIn > 0 ? null : _submitPhone,
    ),
    const SizedBox(height: 8),
    TextButton(
      onPressed: _busy ? null : () => context.go(Routes.login),
      child: const Text(S.registerGoLogin),
    ),
  ];

  List<Widget> _resetStep(String phone) => [
    Text(S.resetCodeFor(phone), textAlign: TextAlign.center),
    const SizedBox(height: 16),
    Form(
      key: _resetForm,
      child: Column(
        children: [
          TextFormField(
            key: const Key('forgot.code'),
            controller: _code,
            enabled: !_busy,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            validator: (v) => RegExp(r'^\d{6}$').hasMatch(v ?? '')
                ? null
                : S.otpCodeInvalidFormat,
            decoration: const InputDecoration(
              labelText: S.otpField,
              prefixIcon: Icon(Icons.sms_outlined),
            ),
          ),
          const SizedBox(height: 16),
          PasswordField(
            key: const Key('forgot.password'),
            controller: _password,
            label: S.newPassword,
            enabled: !_busy,
            validator: Validators.password,
          ),
          const SizedBox(height: 16),
          PasswordField(
            key: const Key('forgot.confirm'),
            controller: _confirm,
            label: S.confirmNewPassword,
            enabled: !_busy,
            textInputAction: TextInputAction.done,
            validator: (v) => Validators.confirmPassword(v, _password.text),
            onSubmitted: (_) => _reset(),
          ),
        ],
      ),
    ),
    const SizedBox(height: 24),
    PrimaryButton(
      key: const Key('forgot.reset'),
      label: S.resetPasswordButton,
      loading: _busy,
      onPressed: _reset,
    ),
    const SizedBox(height: 8),
    TextButton(
      key: const Key('forgot.resend'),
      onPressed: _busy || _resendIn > 0 ? null : _resend,
      child: Text(_resendIn > 0 ? S.otpResendIn(_resendIn) : S.otpResend),
    ),
    TextButton(
      onPressed: _busy
          ? null
          : () => setState(() {
              _codePhone = null;
              _error = null;
              _code.clear();
            }),
      child: const Text(S.changePhone),
    ),
  ];
}
