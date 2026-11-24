// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../core/strings.dart';

/// Shows [message] in a SnackBar, replacing the current one.
void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// For features not built yet (or cut from the project): "Sắp ra mắt".
void showComingSoon(BuildContext context) => showSnack(context, S.comingSoon);
