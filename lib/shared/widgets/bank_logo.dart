// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

/// Bank logo from VietQR's CDN in a round white badge; a bank icon when there
/// is no logo or it cannot be loaded (offline).
class BankLogo extends StatelessWidget {
  const BankLogo({super.key, this.url, this.radius = 20});

  final String? url;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fallback = Icon(
      Icons.account_balance,
      color: scheme.onPrimaryContainer,
      size: radius,
    );
    final logo = url;
    return CircleAvatar(
      radius: radius,
      backgroundColor: logo == null
          ? scheme.primaryContainer
          : scheme.surfaceContainerLowest,
      child: logo == null
          ? fallback
          : Padding(
              padding: EdgeInsets.all(radius * 0.2),
              child: Image.network(
                logo,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => fallback,
              ),
            ),
    );
  }
}
