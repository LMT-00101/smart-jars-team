// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'jars_colors.dart';

/// Midnight: dark navy with mint accents.
final ColorScheme midnightScheme =
    ColorScheme.fromSeed(
      seedColor: const Color(0xFF4DD0A1),
      brightness: Brightness.dark,
    ).copyWith(
      primary: const Color(0xFF4DD0A1),
      onPrimary: const Color(0xFF00382A),
      surface: const Color(0xFF0E1420),
      surfaceContainerLow: const Color(0xFF151D2C),
      surfaceContainer: const Color(0xFF1A2333),
    );

const JarsColors midnightJarsColors = JarsColors(
  success: Color(0xFF4DD0A1),
  danger: Color(0xFFFF6B6B),
  warning: Color(0xFFFFB74D),
  income: Color(0xFF4DD0A1),
  expense: Color(0xFFFF6B6B),
  balanceCardStart: Color(0xFF1E3A5F),
  balanceCardEnd: Color(0xFF2A6F6B),
  onBalanceCard: Color(0xFFE6F1FF),
  mutedText: Color(0xFF94A3B8),
  qrForeground: Color(0xFF111111),
  qrBackground: Color(0xFFFFFFFF),
  radiusSmall: 8,
  radiusMedium: 14,
  radiusLarge: 20,
);
