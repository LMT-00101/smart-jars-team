// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

/// App-specific design tokens that Material's [ColorScheme] does not cover.
/// Widgets read them with `JarsColors.of(context)` instead of hard-coding values.
@immutable
class JarsColors extends ThemeExtension<JarsColors> {
  const JarsColors({
    required this.success,
    required this.danger,
    required this.warning,
    required this.income,
    required this.expense,
    required this.balanceCardStart,
    required this.balanceCardEnd,
    required this.onBalanceCard,
    required this.mutedText,
    required this.qrForeground,
    required this.qrBackground,
    required this.radiusSmall,
    required this.radiusMedium,
    required this.radiusLarge,
  });

  /// Status tag "Thành công".
  final Color success;

  /// Status tag "Thất bại", destructive actions.
  final Color danger;
  final Color warning;

  /// Money coming in (+).
  final Color income;

  /// Money going out (−).
  final Color expense;

  /// Gradient of the balance card on Home.
  final Color balanceCardStart;
  final Color balanceCardEnd;
  final Color onBalanceCard;

  /// Secondary text (captions, hints).
  final Color mutedText;

  /// QR codes stay dark on light in every skin so that any scanner reads them.
  final Color qrForeground;
  final Color qrBackground;

  final double radiusSmall;
  final double radiusMedium;
  final double radiusLarge;

  static JarsColors of(BuildContext context) =>
      Theme.of(context).extension<JarsColors>()!;

  @override
  JarsColors copyWith({
    Color? success,
    Color? danger,
    Color? warning,
    Color? income,
    Color? expense,
    Color? balanceCardStart,
    Color? balanceCardEnd,
    Color? onBalanceCard,
    Color? mutedText,
    Color? qrForeground,
    Color? qrBackground,
    double? radiusSmall,
    double? radiusMedium,
    double? radiusLarge,
  }) => JarsColors(
    success: success ?? this.success,
    danger: danger ?? this.danger,
    warning: warning ?? this.warning,
    income: income ?? this.income,
    expense: expense ?? this.expense,
    balanceCardStart: balanceCardStart ?? this.balanceCardStart,
    balanceCardEnd: balanceCardEnd ?? this.balanceCardEnd,
    onBalanceCard: onBalanceCard ?? this.onBalanceCard,
    mutedText: mutedText ?? this.mutedText,
    qrForeground: qrForeground ?? this.qrForeground,
    qrBackground: qrBackground ?? this.qrBackground,
    radiusSmall: radiusSmall ?? this.radiusSmall,
    radiusMedium: radiusMedium ?? this.radiusMedium,
    radiusLarge: radiusLarge ?? this.radiusLarge,
  );

  @override
  JarsColors lerp(ThemeExtension<JarsColors>? other, double t) {
    if (other is! JarsColors) return this;
    return JarsColors(
      success: Color.lerp(success, other.success, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      income: Color.lerp(income, other.income, t)!,
      expense: Color.lerp(expense, other.expense, t)!,
      balanceCardStart: Color.lerp(
        balanceCardStart,
        other.balanceCardStart,
        t,
      )!,
      balanceCardEnd: Color.lerp(balanceCardEnd, other.balanceCardEnd, t)!,
      onBalanceCard: Color.lerp(onBalanceCard, other.onBalanceCard, t)!,
      mutedText: Color.lerp(mutedText, other.mutedText, t)!,
      qrForeground: Color.lerp(qrForeground, other.qrForeground, t)!,
      qrBackground: Color.lerp(qrBackground, other.qrBackground, t)!,
      radiusSmall: lerpDouble(radiusSmall, other.radiusSmall, t)!,
      radiusMedium: lerpDouble(radiusMedium, other.radiusMedium, t)!,
      radiusLarge: lerpDouble(radiusLarge, other.radiusLarge, t)!,
    );
  }
}
