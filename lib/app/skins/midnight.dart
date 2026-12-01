// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'jars_colors.dart';

/// Midnight: Material Design 1 dark theme (grey surfaces, green primary).
const Color midnightBackground = Color(0xFF303030);
const Color midnightAppBar = Color(0xFF212121);

const ColorScheme midnightScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFF6FC873),
  onPrimary: Color(0xFF000000),
  primaryContainer: Color(0xFF1B5E20),
  onPrimaryContainer: Color(0xFFC8E6C9),
  secondary: Color(0xFFFFC400),
  onSecondary: Color(0xFF212121),
  secondaryContainer: Color(0xFF1B5E20),
  onSecondaryContainer: Color(0xFFC8E6C9),
  error: Color(0xFFFF9A90),
  onError: Color(0xFF000000),
  surface: Color(0xFF424242),
  onSurface: Color(0xFFFFFFFF),
  onSurfaceVariant: Color(0xFFBDBDBD),
  outline: Color(0xFF757575),
  outlineVariant: Color(0xFF616161),
  shadow: Color(0xFF000000),
  surfaceTint: Colors.transparent,
  surfaceContainerLowest: Color(0xFF303030),
  surfaceContainerLow: Color(0xFF424242),
  surfaceContainer: Color(0xFF424242),
  surfaceContainerHigh: Color(0xFF4A4A4A),
  surfaceContainerHighest: Color(0xFF616161),
);

const JarsColors midnightJarsColors = JarsColors(
  success: Color(0xFF81C784),
  danger: Color(0xFFFF9A90),
  warning: Color(0xFFFFB74D),
  income: Color(0xFF81C784),
  expense: Color(0xFFFF9A90),
  balanceCardStart: Color(0xFF2E7D32),
  balanceCardEnd: Color(0xFF2E7D32),
  onBalanceCard: Color(0xFFFFFFFF),
  mutedText: Color(0xFFBDBDBD),
  qrForeground: Color(0xFF111111),
  qrBackground: Color(0xFFFFFFFF),
  radiusSmall: 2,
  radiusMedium: 2,
  radiusLarge: 2,
);
