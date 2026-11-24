// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../app/skins/jars_colors.dart';
import '../../core/money_format.dart';
import '../../core/strings.dart';
import '../../data/models/jar.dart';
import 'jar_avatar.dart';

/// One jar in a list: icon, name, "Tiết kiệm" tag and balance.
class JarTile extends StatelessWidget {
  const JarTile({super.key, required this.jar, this.onTap});

  final Jar jar;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    return ListTile(
      onTap: onTap,
      leading: JarAvatar(icon: jar.icon, color: jar.color),
      title: Text(jar.name),
      subtitle: jar.isSavings
          ? Text(
              S.savingsTag,
              style: theme.textTheme.bodySmall?.copyWith(color: colors.success),
            )
          : null,
      trailing: Text(
        formatMoney(jar.balance),
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
