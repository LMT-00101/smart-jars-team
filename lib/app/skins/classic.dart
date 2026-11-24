// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'jars_colors.dart';

/// Classic: light, green.
final ColorScheme classicScheme = ColorScheme.fromSeed(
  seedColor: const Color(0xFF2E7D32),
  brightness: Brightness.light,
).copyWith(primary: const Color(0xFF2E7D32), surface: const Color(0xFFF7FAF6));

const JarsColors classicJarsColors = JarsColors(
  success: Color(0xFF2E7D32),
  danger: Color(0xFFC62828),
  warning: Color(0xFFEF6C00),
  income: Color(0xFF2E7D32),
  expense: Color(0xFFC62828),
  balanceCardStart: Color(0xFF2E7D32),
  balanceCardEnd: Color(0xFF66BB6A),
  onBalanceCard: Color(0xFFFFFFFF),
  mutedText: Color(0xFF6B7280),
  qrForeground: Color(0xFF111111),
  qrBackground: Color(0xFFFFFFFF),
  radiusSmall: 8,
  radiusMedium: 12,
  radiusLarge: 16,
);
