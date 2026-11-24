// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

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
import '../widgets/password_field.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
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
      // On success the router redirects to Home.
      await ref
          .read(sessionProvider.notifier)
          .signIn(phone: _phone.text.trim(), password: _password.text);
    } catch (e) {
      if (mounted) setState(() => _error = S.errorMessage(e));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: S.loginTitle,
      errorText: _error,
      children: [
        Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                key: const Key('login.phone'),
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
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),
              const SizedBox(height: 16),
              PasswordField(
                key: const Key('login.password'),
                controller: _password,
                label: S.fieldPassword,
                validator: Validators.requiredPassword,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            key: const Key('login.forgot'),
            onPressed: _submitting
                ? null
                : () => context.push(
                    Routes.forgotPassword,
                    extra: _phone.text.trim(),
                  ),
            child: const Text(S.forgotPassword),
          ),
        ),
        const SizedBox(height: 8),
        PrimaryButton(
          key: const Key('login.submit'),
          label: S.loginButton,
          loading: _submitting,
          onPressed: _submit,
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(S.loginNoAccount),
            TextButton(
              onPressed: _submitting ? null : () => context.go(Routes.register),
              child: const Text(S.loginGoRegister),
            ),
          ],
        ),
      ],
    );
  }
}
