import 'package:flutter/material.dart';

/// Visual identity: money green with a warm amber accent.
class AppColors {
  static const navy = Color(0xFF0E5A43);
  static const navyDeep = Color(0xFF093D2D);
  static const teal = Color(0xFFE0A526);
  static const tealSoft = Color(0xFFF8ECCB);
  static const paper = Color(0xFFF3F7F5);
  static const ink = Color(0xFF14212C);
  static const night = Color(0xFF0A141D);
  static const nightSurface = Color(0xFF111F2B);
  static const nightHigh = Color(0xFF182B3A);
  static const nightInk = Color(0xFFE6EDF3);
  static const warn = Color(0xFFC77A12);
  static const bad = Color(0xFFC6423B);
  static const up = Color(0xFF1E8E4E);
  static const down = Color(0xFFC6423B);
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
      surfaceContainerHighest: const Color(0xFFE3E8ED),
      surfaceContainerHigh: const Color(0xFFE9EDF1),
      surfaceContainer: const Color(0xFFEEF1F4),
      surfaceContainerLow: const Color(0xFFF9FAFB),
      outlineVariant: const Color(0xFFDCE2E8),
    );
    return _base(scheme, AppColors.paper);
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.navy, brightness: Brightness.dark).copyWith(
      primary: const Color(0xFF7FD6B4),
      onPrimary: const Color(0xFF00281C),
      secondary: AppColors.teal,
      onSecondary: Colors.white,
      surface: AppColors.nightSurface,
      onSurface: AppColors.nightInk,
      surfaceContainerHighest: const Color(0xFF1F3446),
      surfaceContainerHigh: AppColors.nightHigh,
      surfaceContainer: const Color(0xFF142433),
      surfaceContainerLow: const Color(0xFF0E1A24),
      outlineVariant: const Color(0xFF263B4D),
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
