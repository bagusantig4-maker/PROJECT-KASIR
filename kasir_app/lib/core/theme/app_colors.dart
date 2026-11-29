import 'package:flutter/material.dart';

/// Palet warna premium bergaya Apple dengan responsivitas & kejelasan native.
class AppColors {
  AppColors._();

  // Primary Accent (Biru Elegan Apple / Kasirku)
  static const Color primary = Color(0xFF0066EE);
  static const Color primaryLight = Color(0xFF2E82F7);
  static const Color primaryDark = Color(0xFF0052C2);
  static const Color primaryMuted = Color(0x1A0066EE);

  // Semantic Status Colors
  static const Color success = Color(0xFF34C759); // Apple Green
  static const Color successMuted = Color(0x1A34C759);
  static const Color warning = Color(0xFFFF9500); // Apple Orange/Amber
  static const Color warningMuted = Color(0x1AFF9500);
  static const Color error = Color(0xFFFF3B30); // Apple Red
  static const Color errorMuted = Color(0x1AFF3B30);
  static const Color info = Color(0xFF5AC8FA); // Apple Cyan
  static const Color infoMuted = Color(0x1A5AC8FA);

  // Light Mode Surfaces & Neutrals
  static const Color lightBg = Color(0xFFF6F8FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceSecondary = Color(0xFFF0F2F5);
  static const Color lightSurfaceTertiary = Color(0xFFE5E8EC);
  static const Color lightBorder = Color(0xFFE2E5E9);
  static const Color lightBorderHairline = Color(0xFFECEFF2);
  static const Color lightGlass = Color(0xE6FFFFFF); // 90% opacity for frosted blur

  // Light Mode Typography
  static const Color lightTextPrimary = Color(0xFF111827);
  static const Color lightTextSecondary = Color(0xFF6B7280);
  static const Color lightTextTertiary = Color(0xFF9CA3AF);

  // Dark Mode Surfaces & Neutrals
  static const Color darkBg = Color(0xFF0B0E14);
  static const Color darkSurface = Color(0xFF161B22);
  static const Color darkSurfaceSecondary = Color(0xFF21262D);
  static const Color darkSurfaceTertiary = Color(0xFF2D333B);
  static const Color darkBorder = Color(0xFF30363D);
  static const Color darkBorderHairline = Color(0xFF21262D);
  static const Color darkGlass = Color(0xE6161B22);

  // Dark Mode Typography
  static const Color darkTextPrimary = Color(0xFFF3F4F6);
  static const Color darkTextSecondary = Color(0xFF9CA3AF);
  static const Color darkTextTertiary = Color(0xFF6B7280);
}
