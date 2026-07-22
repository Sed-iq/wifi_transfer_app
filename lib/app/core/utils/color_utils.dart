import 'package:flutter/material.dart';

/// Centralized color palette for the app, expressed as hex codes.
///
/// Never inline `Color(0x...)` literals elsewhere in the codebase — add a
/// named constant here instead so every screen stays visually consistent
/// and themeable from a single source of truth.
///
/// This file intentionally only defines raw color values. Theme wiring
/// (which colors map to which `ThemeData` slots) lives in
/// `lib/app/core/theme/app_theme.dart`.
class ColorUtils {
  ColorUtils._();

  // ---------------------------------------------------------------------
  // Brand / accent
  // ---------------------------------------------------------------------
  static const Color primary = Color(0xFF2F6FED);
  static const Color primaryDark = Color(0xFF5B8DEF);
  static const Color accent = Color(0xFF00B894);
  static const Color error = Color(0xFFE64C3C);
  static const Color warning = Color(0xFFF5A623);

  // ---------------------------------------------------------------------
  // Light palette
  // ---------------------------------------------------------------------
  static const Color lightBackground = Color(0xFFF7F8FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceVariant = Color(0xFFEDEFF3);
  static const Color lightBorder = Color(0xFFDADEE4);
  static const Color lightTextPrimary = Color(0xFF1B1E24);
  static const Color lightTextSecondary = Color(0xFF6B7280);
  static const Color lightIcon = Color(0xFF4B5160);

  // ---------------------------------------------------------------------
  // Dark palette
  // ---------------------------------------------------------------------
  static const Color darkBackground = Color(0xFF121317);
  static const Color darkSurface = Color(0xFF1C1E24);
  static const Color darkSurfaceVariant = Color(0xFF262933);
  static const Color darkBorder = Color(0xFF343842);
  static const Color darkTextPrimary = Color(0xFFF2F3F5);
  static const Color darkTextSecondary = Color(0xFFA0A5B1);
  static const Color darkIcon = Color(0xFFC3C7D1);

  // ---------------------------------------------------------------------
  // Status
  // ---------------------------------------------------------------------
  static const Color success = Color(0xFF27AE60);
  static const Color offline = Color(0xFF9AA0AC);
}
