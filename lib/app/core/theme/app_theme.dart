import 'package:flutter/material.dart';

import '../utils/color_utils.dart';

/// Builds the app's light and dark [ThemeData] from the centralized
/// [ColorUtils] palette. Screens should always read colors via
/// `Theme.of(context)` (or `ColorUtils` directly for values that have no
/// ThemeData slot) rather than hardcoding colors inline.
class AppTheme {
  AppTheme._();

  static ThemeData get light {
    const colorScheme = ColorScheme.light(
      primary: ColorUtils.primary,
      secondary: ColorUtils.accent,
      error: ColorUtils.error,
      surface: ColorUtils.lightSurface,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: ColorUtils.lightTextPrimary,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: ColorUtils.lightBackground,
      appBarTheme: const AppBarTheme(
        backgroundColor: ColorUtils.lightSurface,
        foregroundColor: ColorUtils.lightTextPrimary,
        elevation: 0,
      ),
      cardColor: ColorUtils.lightSurface,
      dividerColor: ColorUtils.lightBorder,
      iconTheme: const IconThemeData(color: ColorUtils.lightIcon),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: ColorUtils.lightTextPrimary),
        bodyMedium: TextStyle(color: ColorUtils.lightTextPrimary),
        bodySmall: TextStyle(color: ColorUtils.lightTextSecondary),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: ColorUtils.primary,
          foregroundColor: Colors.white,
        ),
      ),
    );
  }

  static ThemeData get dark {
    const colorScheme = ColorScheme.dark(
      primary: ColorUtils.primaryDark,
      secondary: ColorUtils.accent,
      error: ColorUtils.error,
      surface: ColorUtils.darkSurface,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: ColorUtils.darkTextPrimary,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: ColorUtils.darkBackground,
      appBarTheme: const AppBarTheme(
        backgroundColor: ColorUtils.darkSurface,
        foregroundColor: ColorUtils.darkTextPrimary,
        elevation: 0,
      ),
      cardColor: ColorUtils.darkSurface,
      dividerColor: ColorUtils.darkBorder,
      iconTheme: const IconThemeData(color: ColorUtils.darkIcon),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: ColorUtils.darkTextPrimary),
        bodyMedium: TextStyle(color: ColorUtils.darkTextPrimary),
        bodySmall: TextStyle(color: ColorUtils.darkTextSecondary),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: ColorUtils.primaryDark,
          foregroundColor: Colors.white,
        ),
      ),
    );
  }
}
