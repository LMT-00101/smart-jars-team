// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'jars_colors.dart';

/// Classic: Material Design 1, light, green primary with amber accent.
const Color classicBackground = Color(0xFFEEEEEE);
const Color classicAppBar = Color(0xFF2E7D32);

const ColorScheme classicScheme = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF2E7D32),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFE8F5E9),
  onPrimaryContainer: Color(0xFF2E7D32),
  secondary: Color(0xFFFFC400),
  onSecondary: Color(0xFF212121),
  secondaryContainer: Color(0xFFC8E6C9),
  onSecondaryContainer: Color(0xFF1B5E20),
  error: Color(0xFFC62828),
  onError: Color(0xFFFFFFFF),
  surface: Color(0xFFFFFFFF),
  onSurface: Color(0xFF212121),
  onSurfaceVariant: Color(0xFF616161),
  outline: Color(0xFFBDBDBD),
  outlineVariant: Color(0xFFE0E0E0),
  shadow: Color(0xFF000000),
  surfaceTint: Colors.transparent,
  surfaceContainerLowest: Color(0xFFFFFFFF),
  surfaceContainerLow: Color(0xFFFFFFFF),
  surfaceContainer: Color(0xFFFFFFFF),
  surfaceContainerHigh: Color(0xFFF5F5F5),
  surfaceContainerHighest: Color(0xFFE0E0E0),
);

const JarsColors classicJarsColors = JarsColors(
  success: Color(0xFF2E7D32),
  danger: Color(0xFFC62828),
  warning: Color(0xFFC23D00),
  income: Color(0xFF2E7D32),
  expense: Color(0xFFC62828),
  balanceCardStart: Color(0xFF2E7D32),
  balanceCardEnd: Color(0xFF2E7D32),
  onBalanceCard: Color(0xFFFFFFFF),
  mutedText: Color(0xFF616161),
  qrForeground: Color(0xFF111111),
  qrBackground: Color(0xFFFFFFFF),
  radiusSmall: 2,
  radiusMedium: 2,
  radiusLarge: 2,
);
