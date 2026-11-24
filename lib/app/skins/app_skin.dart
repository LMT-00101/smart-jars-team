// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../core/strings.dart';
import 'classic.dart';
import 'jars_colors.dart';
import 'midnight.dart';

enum AppSkin {
  classic(S.skinClassic),
  midnight(S.skinMidnight);

  const AppSkin(this.label);

  final String label;

  static AppSkin fromName(String? name) => AppSkin.values.firstWhere(
    (s) => s.name == name,
    orElse: () => AppSkin.classic,
  );

  ThemeData get theme => switch (this) {
    AppSkin.classic => buildSkinTheme(classicScheme, classicJarsColors),
    AppSkin.midnight => buildSkinTheme(midnightScheme, midnightJarsColors),
  };
}

/// Shared component layout for every skin; only colors differ between skins.
ThemeData buildSkinTheme(ColorScheme scheme, JarsColors jars) {
  final medium = BorderRadius.circular(jars.radiusMedium);
  final large = BorderRadius.circular(jars.radiusLarge);
  const buttonPadding = EdgeInsets.symmetric(horizontal: 24, vertical: 16);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    extensions: [jars],
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      centerTitle: true,
      elevation: 0,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: large),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: buttonPadding,
        shape: RoundedRectangleBorder(borderRadius: medium),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        padding: buttonPadding,
        shape: RoundedRectangleBorder(borderRadius: medium),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
      border: OutlineInputBorder(borderRadius: medium),
      enabledBorder: OutlineInputBorder(
        borderRadius: medium,
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surfaceContainer,
      indicatorColor: scheme.primaryContainer,
    ),
  );
}
