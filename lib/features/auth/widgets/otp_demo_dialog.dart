// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../../app/skins/jars_colors.dart';
import '../../../core/strings.dart';
import '../../../data/models/otp_challenge.dart';

/// Shows the simulated OTP (demo) in place of an SMS. With a real SMS gateway
/// (no `demoCode`), only a "code sent" SnackBar is shown.
Future<void> showOtpDelivery(BuildContext context, OtpChallenge challenge) {
  final code = challenge.demoCode;
  if (code == null) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text(S.otpSent)));
    return Future.value();
  }
  return showDialog<void>(
    context: context,
    builder: (context) => OtpDemoDialog(code: code),
  );
}

class OtpDemoDialog extends StatelessWidget {
  const OtpDemoDialog({super.key, required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final jars = JarsColors.of(context);
    return AlertDialog(
      icon: Icon(Icons.sms_outlined, color: theme.colorScheme.primary),
      title: const Text(S.otpDemoTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            S.otpDemoBody,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(color: jars.mutedText),
          ),
          const SizedBox(height: 16),
          SelectableText(
            code,
            key: const Key('otp.demoCode'),
            textAlign: TextAlign.center,
            style: theme.textTheme.displaySmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.bold,
              letterSpacing: 8,
            ),
          ),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(S.otpDemoOk),
        ),
      ],
    );
  }
}
