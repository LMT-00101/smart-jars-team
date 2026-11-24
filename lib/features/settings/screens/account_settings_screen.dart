// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/skins/jars_colors.dart';
import '../../../core/exceptions.dart';
import '../../../core/strings.dart';
import '../../../core/validators.dart';
import '../../../data/providers.dart';
import '../../../shared/widgets/info_row.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/snack.dart';
import '../../auth/providers.dart';
import '../../auth/widgets/password_field.dart';

/// "Cài đặt tài khoản": display name, read-only phone/email, change password.
/// A Column (not a lazy ListView) so every field of each form is validated.
class AccountSettingsScreen extends ConsumerStatefulWidget {
  const AccountSettingsScreen({super.key});

  @override
  ConsumerState<AccountSettingsScreen> createState() =>
      _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends ConsumerState<AccountSettingsScreen> {
  final _nameForm = GlobalKey<FormState>();
  final _passwordForm = GlobalKey<FormState>();
  late final TextEditingController _name;
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _savingName = false;
  bool _savingPassword = false;

  /// Shown under "Mật khẩu hiện tại" when Firebase rejects it.
  String? _currentError;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(
      text: ref.read(sessionProvider).profile?.displayName ?? '',
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    if (!_nameForm.currentState!.validate()) return;
    final name = _name.text.trim();
    if (name == ref.read(sessionProvider).profile?.displayName) {
      showSnack(context, S.nameUnchanged);
      return;
    }
    setState(() => _savingName = true);
    try {
      await ref.read(sessionProvider.notifier).updateProfile(displayName: name);
      if (mounted) showSnack(context, S.nameSaved);
    } catch (e) {
      if (mounted) showSnack(context, S.errorMessage(e));
    } finally {
      if (mounted) setState(() => _savingName = false);
    }
  }

  Future<void> _changePassword() async {
    setState(() => _currentError = null);
    if (!_passwordForm.currentState!.validate()) return;
    setState(() => _savingPassword = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .changePassword(
            currentPassword: _current.text,
            newPassword: _new.text,
          );
      if (!mounted) return;
      _current.clear();
      _new.clear();
      _confirm.clear();
      showSnack(context, S.passwordChanged);
    } on AppException catch (e) {
      if (!mounted) return;
      if (e.code == 'invalid_credentials') {
        setState(() => _currentError = S.currentPasswordWrong);
        _passwordForm.currentState!.validate();
      } else {
        showSnack(context, S.errorMessage(e));
      }
    } catch (e) {
      if (mounted) showSnack(context, S.errorMessage(e));
    } finally {
      if (mounted) setState(() => _savingPassword = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(sessionProvider).profile;
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text(S.accountSettings)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(S.profileSection, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Form(
              key: _nameForm,
              child: TextFormField(
                controller: _name,
                enabled: !_savingName,
                maxLength: Validators.maxDisplayNameLength,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: S.fieldDisplayName,
                ),
                validator: Validators.displayName,
              ),
            ),
            PrimaryButton(
              label: S.saveName,
              onPressed: _saveName,
              loading: _savingName,
            ),
            const SizedBox(height: 16),
            if (profile != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    children: [
                      InfoRow(S.fieldPhone, value: profile.phone),
                      InfoRow(S.accountNo, value: profile.accountNo),
                      InfoRow(S.fieldEmail, value: profile.email ?? '—'),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 4),
            Text(
              S.readOnlyHint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.mutedText,
              ),
            ),
            const SizedBox(height: 24),
            Text(S.changePassword, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Form(
              key: _passwordForm,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PasswordField(
                    controller: _current,
                    label: S.currentPassword,
                    enabled: !_savingPassword,
                    validator: (v) {
                      if (v == null || v.isEmpty) return S.passwordRequired;
                      return _currentError;
                    },
                  ),
                  const SizedBox(height: 12),
                  PasswordField(
                    controller: _new,
                    label: S.newPassword,
                    enabled: !_savingPassword,
                    validator: (v) {
                      final error = Validators.password(v);
                      if (error != null) return error;
                      return v == _current.text ? S.newPasswordSameAsOld : null;
                    },
                  ),
                  const SizedBox(height: 12),
                  PasswordField(
                    controller: _confirm,
                    label: S.confirmNewPassword,
                    enabled: !_savingPassword,
                    validator: (v) => Validators.confirmPassword(v, _new.text),
                  ),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: S.changePassword,
                    onPressed: _changePassword,
                    loading: _savingPassword,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
