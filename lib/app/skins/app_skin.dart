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
    AppSkin.classic => buildSkinTheme(
      classicScheme,
      classicJarsColors,
      background: classicBackground,
      appBar: classicAppBar,
    ),
    AppSkin.midnight => buildSkinTheme(
      midnightScheme,
      midnightJarsColors,
      background: midnightBackground,
      appBar: midnightAppBar,
    ),
  };
}

/// Shared Material Design 1 component styling for every skin; only colors
/// differ between skins. [background] is the Scaffold color, [appBar] the
/// app bar color (its text/icons are always [ColorScheme.onPrimary]-like white).
ThemeData buildSkinTheme(
  ColorScheme scheme,
  JarsColors jars, {
  required Color background,
  required Color appBar,
}) {
  final radius = BorderRadius.circular(jars.radiusMedium);
  final shape = RoundedRectangleBorder(borderRadius: radius);
  const buttonPadding = EdgeInsets.symmetric(horizontal: 24, vertical: 16);
  const clear = Colors.transparent;
  const onAppBar = Color(0xFFFFFFFF);
  final isDark = scheme.brightness == Brightness.dark;
  final navColor = isDark ? scheme.surface : scheme.surfaceContainerLowest;

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    dividerColor: scheme.outlineVariant,
    extensions: [jars],
    appBarTheme: AppBarTheme(
      backgroundColor: appBar,
      foregroundColor: onAppBar,
      iconTheme: const IconThemeData(color: onAppBar),
      actionsIconTheme: const IconThemeData(color: onAppBar),
      surfaceTintColor: clear,
      shadowColor: Colors.black,
      centerTitle: false,
      elevation: 4,
      scrolledUnderElevation: 4,
    ),
    cardTheme: CardThemeData(
      elevation: 2,
      color: scheme.surface,
      surfaceTintColor: clear,
      shadowColor: Colors.black,
      shape: shape,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: buttonPadding,
        elevation: 2,
        shape: shape,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        padding: buttonPadding,
        elevation: 2,
        shape: shape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        padding: buttonPadding,
        foregroundColor: scheme.primary,
        side: BorderSide(color: scheme.outline),
        shape: shape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: scheme.primary,
        shape: shape,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.secondary,
      foregroundColor: scheme.onSecondary,
      elevation: 6,
      shape: const StadiumBorder(),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: navColor,
      surfaceTintColor: clear,
      shadowColor: Colors.black,
      elevation: 8,
      height: 56,
      indicatorColor: clear,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? scheme.primary
              : _navUnselected(scheme),
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: scheme.primary,
              )
            : TextStyle(fontSize: 11, color: _navUnselected(scheme)),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: WidgetStatePropertyAll(shape),
        side: WidgetStatePropertyAll(BorderSide(color: scheme.outline)),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.secondaryContainer
              : null,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.onSecondaryContainer
              : scheme.onSurface,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: false,
      border: UnderlineInputBorder(
        borderSide: BorderSide(color: scheme.outline),
      ),
      enabledBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: scheme.outline),
      ),
      focusedBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
      errorBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: jars.danger),
      ),
      focusedErrorBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: jars.danger, width: 2),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: clear,
      elevation: 24,
      shape: shape,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: clear,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(jars.radiusMedium),
        ),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: scheme.surface,
      surfaceTintColor: clear,
      elevation: 8,
      shape: shape,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.fixed,
      backgroundColor: const Color(0xFF323232),
      contentTextStyle: const TextStyle(color: Color(0xFFFFFFFF)),
      actionTextColor: scheme.secondary,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      linearMinHeight: 4,
      linearTrackColor: scheme.surfaceContainerHighest,
    ),
    chipTheme: ChipThemeData(shape: shape),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant, thickness: 1),
  );
}

Color _navUnselected(ColorScheme scheme) => scheme.brightness == Brightness.dark
    ? scheme.onSurfaceVariant
    : const Color(0xFF757575);
