import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// ألوان وثيمات تطبيق "السكينة - تلاوات قرآنية":
/// - الوضع النهاري الهادئ (#F8F9FA مع لمسات أخضر زمردي داكن)
/// - الوضع الليلي العميق OLED (#000000 مريح للعين قبل النوم)
class AppTheme {
  AppTheme._();

  // Light Palette (Calm Warm Off-White + Deep Emerald)
  static const Color lightBackground = Color(0xFFF8F9FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceVariant = Color(0xFFEEF3F0);
  static const Color lightEmerald = Color(0xFF0F5132);
  static const Color lightEmeraldAccent = Color(0xFF198754);
  static const Color lightEmeraldSoft = Color(0xFFDCEEE5);
  static const Color lightGold = Color(0xFFB5893D);
  static const Color lightTextPrimary = Color(0xFF14211B);
  static const Color lightTextSecondary = Color(0xFF5A6D63);
  static const Color lightBorder = Color(0xFFE2EAE5);

  // Dark Palette (True OLED Black + Soothing Muted Emerald)
  static const Color darkBackground = Color(0xFF000000);
  static const Color darkSurface = Color(0xFF0B0F0D);
  static const Color darkSurfaceElevated = Color(0xFF121916);
  static const Color darkEmerald = Color(0xFF28B476);
  static const Color darkEmeraldDeep = Color(0xFF145C3C);
  static const Color darkEmeraldSoft = Color(0xFF102A1E);
  static const Color darkGold = Color(0xFFC9A45C);
  static const Color darkTextPrimary = Color(0xFFE8F0EC);
  static const Color darkTextSecondary = Color(0xFF83988D);
  static const Color darkBorder = Color(0xFF1B2620);

  static ThemeData lightTheme() {
    final baseTextTheme = GoogleFonts.tajawalTextTheme(
      ThemeData.light().textTheme,
    ).apply(
      bodyColor: lightTextPrimary,
      displayColor: lightTextPrimary,
    );

    const colorScheme = ColorScheme.light(
      primary: lightEmerald,
      onPrimary: Colors.white,
      primaryContainer: lightEmeraldSoft,
      onPrimaryContainer: lightEmerald,
      secondary: lightGold,
      onSecondary: Colors.white,
      surface: lightSurface,
      onSurface: lightTextPrimary,
      surfaceContainerHighest: lightSurfaceVariant,
      outlineVariant: lightBorder,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: lightBackground,
      textTheme: baseTextTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: lightBackground,
        foregroundColor: lightTextPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: baseTextTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: lightTextPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: lightSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: lightBorder, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: lightSurface,
        hintStyle: baseTextTheme.bodyMedium?.copyWith(
          color: lightTextSecondary,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: lightEmerald, width: 1.5),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: lightEmerald,
        inactiveTrackColor: lightEmeraldSoft,
        thumbColor: lightEmerald,
        overlayColor: lightEmerald.withValues(alpha: 0.14),
        trackHeight: 4,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: lightTextPrimary,
        contentTextStyle: baseTextTheme.bodyMedium?.copyWith(
          color: Colors.white,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  static ThemeData darkTheme() {
    final baseTextTheme = GoogleFonts.tajawalTextTheme(
      ThemeData.dark().textTheme,
    ).apply(
      bodyColor: darkTextPrimary,
      displayColor: darkTextPrimary,
    );

    const colorScheme = ColorScheme.dark(
      primary: darkEmerald,
      onPrimary: Color(0xFF041A10),
      primaryContainer: darkEmeraldSoft,
      onPrimaryContainer: darkEmerald,
      secondary: darkGold,
      onSecondary: Color(0xFF1A1407),
      surface: darkSurface,
      onSurface: darkTextPrimary,
      surfaceContainerHighest: darkSurfaceElevated,
      outlineVariant: darkBorder,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: darkBackground,
      textTheme: baseTextTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: darkBackground,
        foregroundColor: darkTextPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: baseTextTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: darkTextPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: darkSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: darkBorder, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkSurface,
        hintStyle: baseTextTheme.bodyMedium?.copyWith(
          color: darkTextSecondary,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: darkEmerald, width: 1.5),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: darkEmerald,
        inactiveTrackColor: darkEmeraldSoft,
        thumbColor: darkEmerald,
        overlayColor: darkEmerald.withValues(alpha: 0.16),
        trackHeight: 4,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: darkSurfaceElevated,
        contentTextStyle: baseTextTheme.bodyMedium?.copyWith(
          color: darkTextPrimary,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: darkBorder),
        ),
      ),
    );
  }
}
