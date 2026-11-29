import 'package:flutter/material.dart';
import 'theme/app_colors.dart';
import 'theme/app_radii.dart';
import 'theme/app_typography.dart';

export 'theme/app_colors.dart';
export 'theme/app_radii.dart';
export 'theme/app_shadows.dart';
export 'theme/app_typography.dart';

/// Seed color Material 3 untuk Kasirku (Biru #1565C0).
const Color appSeedColor = Color(0xFF1565C0);

/// Warna semantik pendukung sesuai spesifikasi.
const Color semanticSuccess = Color(0xFF2E7D32);
const Color semanticWarning = Color(0xFFF57F17);

/// ButtonStyle standar untuk tombol aksi utama layar (cth: tombol "BAYAR", "SIMPAN").
/// Spesifikasi: Tinggi 56dp, radius 14dp, font tebal 16sp dengan elevasi halus.
final ButtonStyle primaryActionButtonStyle = FilledButton.styleFrom(
  minimumSize: const Size.fromHeight(56),
  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
  backgroundColor: AppColors.primary,
  foregroundColor: Colors.white,
  elevation: 0,
  shape: RoundedRectangleBorder(
    borderRadius: AppRadii.borderMd,
  ),
  textStyle: const TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
  ),
);

/// Tema terang (Light Mode) Kasirku bergaya Apple dengan estetika bersih.
ThemeData get appThemeLight => _buildTheme(Brightness.light);

/// Tema gelap (Dark Mode) Kasirku dengan latar belakang kontras tinggi & nyaman di mata.
ThemeData get appThemeDark => _buildTheme(Brightness.dark);

/// Alias kompatibilitas tema default.
ThemeData get appTheme => appThemeLight;

ThemeData _buildTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;

  final colorScheme = ColorScheme.fromSeed(
    seedColor: appSeedColor,
    primary: AppColors.primary,
    brightness: brightness,
    surface: isDark ? AppColors.darkSurface : AppColors.lightSurface,
    surfaceContainerLowest: isDark ? AppColors.darkBg : AppColors.lightBg,
    surfaceContainerLow: isDark ? AppColors.darkSurface : AppColors.lightSurface,
    surfaceContainer: isDark ? AppColors.darkSurfaceSecondary : AppColors.lightSurfaceSecondary,
    surfaceContainerHigh: isDark ? AppColors.darkSurfaceTertiary : AppColors.lightSurfaceTertiary,
    outline: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
    outlineVariant: isDark ? AppColors.darkBorder : AppColors.lightBorder,
  );

  final textPrimary = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
  final textSecondary = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    brightness: brightness,
    scaffoldBackgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,

    // Target sentuh minimal 48dp
    materialTapTargetSize: MaterialTapTargetSize.padded,
    visualDensity: VisualDensity.standard,

    // AppBar Styling bergaya iOS/Cupertino minimalis
    appBarTheme: AppBarTheme(
      elevation: 0,
      scrolledUnderElevation: 0.5,
      centerTitle: false,
      backgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
      foregroundColor: textPrimary,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: AppTypography.titleLarge.copyWith(
        color: textPrimary,
      ),
    ),

    // Card Theme bergaya Squircle Apple dengan border hairline elegan
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.borderLg,
        side: BorderSide(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorderHairline,
          width: 1,
        ),
      ),
    ),

    // Styling tombol aksi
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.borderMd,
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        elevation: 1,
        shadowColor: isDark ? Colors.black45 : Colors.black12,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.borderMd,
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        side: BorderSide(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1.2,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.borderMd,
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),

    // Input decoration rapi & mudah diakses
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: isDark ? AppColors.darkSurfaceSecondary : AppColors.lightSurface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: AppRadii.borderMd,
        borderSide: BorderSide(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: AppRadii.borderMd,
        borderSide: BorderSide(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppRadii.borderMd,
        borderSide: const BorderSide(
          color: AppColors.primary,
          width: 1.8,
        ),
      ),
      hintStyle: AppTypography.bodyMedium.copyWith(
        color: textSecondary,
      ),
    ),

    // Bottom Navigation Bar Theme
    navigationBarTheme: NavigationBarThemeData(
      elevation: 0,
      backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
      indicatorColor: isDark ? AppColors.primary.withValues(alpha: 0.25) : AppColors.primaryMuted,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final isSelected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 12,
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          color: isSelected ? AppColors.primary : textSecondary,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final isSelected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: isSelected ? AppColors.primary : textSecondary,
          size: 24,
        );
      }),
    ),

    // Chip Theme kontras tinggi
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.borderPill,
        side: BorderSide(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
      ),
      backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
      selectedColor: isDark ? AppColors.primary.withValues(alpha: 0.25) : const Color(0x240066EE),
      labelStyle: TextStyle(
        fontWeight: FontWeight.w600,
        fontSize: 13,
        color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
      ),
      secondaryLabelStyle: const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 13,
        color: AppColors.primary,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    ),

    // Divider Theme
    dividerTheme: DividerThemeData(
      color: isDark ? AppColors.darkBorderHairline : AppColors.lightBorderHairline,
      thickness: 1,
      space: 1,
    ),

    // BottomSheet Theme
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadii.sheetTop,
      ),
      dragHandleColor: textSecondary.withValues(alpha: 0.4),
      dragHandleSize: const Size(36, 4),
    ),

    // Tipografi Material 3 yang disempurnakan
    typography: Typography.material2021(),
  );
}

extension KasirThemeExtension on ThemeData {
  /// Akses cepat ke style tombol aksi utama 56dp.
  ButtonStyle get primaryActionButton => primaryActionButtonStyle;
}
