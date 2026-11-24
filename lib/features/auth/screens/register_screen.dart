// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/strings.dart';
import '../../../core/validators.dart';
import '../../../shared/widgets/primary_button.dart';
import '../providers.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/otp_demo_dialog.dart';
import '../widgets/password_field.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      // Step 1: request the OTP, show the simulated SMS, go to the OTP screen.
      final challenge = await ref
          .read(registrationProvider.notifier)
          .start(
            RegistrationDraft(
              displayName: _name.text.trim(),
              phone: _phone.text.trim(),
              email: _email.text.trim(),
              password: _password.text,
            ),
          );
      if (!mounted) return;
      await showOtpDelivery(context, challenge);
      if (mounted) unawaited(context.push(Routes.registerOtp));
    } catch (e) {
      if (mounted) setState(() => _error = S.errorMessage(e));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: S.registerTitle,
      errorText: _error,
      children: [
        Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                key: const Key('register.name'),
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                validator: Validators.displayName,
                decoration: const InputDecoration(
                  labelText: S.fieldDisplayName,
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('register.phone'),
                controller: _phone,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                validator: Validators.phone,
                decoration: const InputDecoration(
                  labelText: S.fieldPhone,
                  helperText: S.registerPhoneHint,
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('register.email'),
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                validator: Validators.email,
                decoration: const InputDecoration(
                  labelText: S.fieldEmail,
                  helperText: S.registerEmailHint,
                  prefixIcon: Icon(Icons.email_outlined),
                ),
              ),
              const SizedBox(height: 16),
              PasswordField(
                key: const Key('register.password'),
                controller: _password,
                label: S.fieldPassword,
                validator: Validators.password,
              ),
              const SizedBox(height: 16),
              PasswordField(
                key: const Key('register.confirm'),
                controller: _confirm,
                label: S.fieldConfirmPassword,
                validator: (v) => Validators.confirmPassword(v, _password.text),
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        PrimaryButton(
          key: const Key('register.submit'),
          label: S.registerButton,
          loading: _submitting,
          onPressed: _submit,
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(S.registerHaveAccount),
            TextButton(
              onPressed: _submitting ? null : () => context.go(Routes.login),
              child: const Text(S.registerGoLogin),
            ),
          ],
        ),
      ],
    );
  }
}
