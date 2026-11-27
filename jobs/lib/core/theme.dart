import 'package:flutter/material.dart';

/// Visual identity: deep indigo (trust, careers) with a warm coral spark for AI actions.
class AppColors {
  static const navy = Color(0xFF2E2391);
  static const navyDeep = Color(0xFF1E1766);
  static const teal = Color(0xFFFF7A45);
  static const tealSoft = Color(0xFFFFE6DA);
  static const paper = Color(0xFFF5F4FB);
  static const ink = Color(0xFF17152B);
  static const night = Color(0xFF0D0B1E);
  static const nightSurface = Color(0xFF16132E);
  static const nightHigh = Color(0xFF201C40);
  static const nightInk = Color(0xFFECEAF7);
  static const warn = Color(0xFFC77A12);
  static const bad = Color(0xFFC6423B);
}

class AppTheme {
  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.navy, brightness: Brightness.light).copyWith(
      primary: AppColors.navy,
      onPrimary: Colors.white,
      secondary: AppColors.teal,
      onSecondary: Colors.white,
      surface: Colors.white,
      onSurface: AppColors.ink,
      surfaceContainerHighest: const Color(0xFFE6E4F2),
      surfaceContainerHigh: const Color(0xFFECEAF6),
      surfaceContainer: const Color(0xFFF0EFF8),
      surfaceContainerLow: const Color(0xFFFAFAFD),
      outlineVariant: const Color(0xFFDEDBEE),
    );
    return _base(scheme, AppColors.paper);
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.navy, brightness: Brightness.dark).copyWith(
      primary: const Color(0xFFB3A8FF),
      onPrimary: const Color(0xFF1A1170),
      secondary: AppColors.teal,
      onSecondary: Colors.white,
      surface: AppColors.nightSurface,
      onSurface: AppColors.nightInk,
      surfaceContainerHighest: const Color(0xFF2A2552),
      surfaceContainerHigh: AppColors.nightHigh,
      surfaceContainer: const Color(0xFF1B1838),
      surfaceContainerLow: const Color(0xFF120F27),
      outlineVariant: const Color(0xFF2F2A55),
    );
    return _base(scheme, AppColors.night);
  }

  static ThemeData _base(ColorScheme scheme, Color bg) {
    final base = ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      fontFamily: 'Cairo',
      fontFamilyFallback: const ['NotoColorEmoji'],
    );
    return base.copyWith(
      scaffoldBackgroundColor: bg,
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: scheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primary.withValues(alpha: .18),
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(fontFamily: 'Cairo', fontSize: 12, fontWeight: FontWeight.w600, color: scheme.onSurface),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          textStyle: const WidgetStatePropertyAll(TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700)),
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }
}
