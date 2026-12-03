import 'package:flutter/material.dart';

/// Playful violet to pink, with a warm gold for highlights.
class AppColors {
  static const indigo = Color(0xFF6A2FD6);
  static const indigoDeep = Color(0xFFC2397F);
  static const gold = Color(0xFFFFC94D);
  static const goldSoft = Color(0xFFF3E6CC);
  static const paper = Color(0xFFF6F3FB);
  static const ink = Color(0xFF1E1530);
  static const night = Color(0xFF120A26);
  static const nightSurface = Color(0xFF1B1236);
  static const nightHigh = Color(0xFF261A48);
  static const nightInk = Color(0xFFEFEAFB);
  static const calm = Color(0xFF6A2FD6);
  static const warn = Color(0xFFB5652B);
  static const boy = Color(0xFF2F7DB8);
  static const girl = Color(0xFFD27D8E);
}

class AppTheme {
  /// Extra fallback families (screenshots load Noto symbol fonts under these names;
  /// on phones the system fallback already covers the symbols).
  static List<String> fallback = const [];

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.indigo, brightness: Brightness.light).copyWith(
      primary: AppColors.indigo,
      onPrimary: Colors.white,
      secondary: AppColors.gold,
      onSecondary: AppColors.ink,
      surface: Colors.white,
      onSurface: AppColors.ink,
      surfaceContainerHighest: const Color(0xFFE6E2D9),
      surfaceContainerHigh: const Color(0xFFEFEBE1),
      surfaceContainer: const Color(0xFFF2EFE7),
      surfaceContainerLow: const Color(0xFFFBFAF7),
      outlineVariant: const Color(0xFFE2DDD0),
    );
    return _base(scheme, AppColors.paper);
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.indigo, brightness: Brightness.dark).copyWith(
      primary: const Color(0xFFC9B2FF),
      onPrimary: const Color(0xFF2A0E66),
      secondary: AppColors.gold,
      onSecondary: AppColors.ink,
      surface: AppColors.nightSurface,
      onSurface: AppColors.nightInk,
      surfaceContainerHighest: const Color(0xFF2E2252),
      surfaceContainerHigh: AppColors.nightHigh,
      surfaceContainer: const Color(0xFF20173D),
      surfaceContainerLow: const Color(0xFF150D2C),
      outlineVariant: const Color(0xFF33285A),
    );
    return _base(scheme, AppColors.night);
  }

  static ThemeData _base(ColorScheme scheme, Color bg) {
    final base = ThemeData(colorScheme: scheme, useMaterial3: true, fontFamily: 'Cairo', fontFamilyFallback: fallback);
    return base.copyWith(
      scaffoldBackgroundColor: bg,
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(fontFamily: 'Cairo', fontSize: 20, fontWeight: FontWeight.w800, color: scheme.onSurface),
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
        indicatorColor: AppColors.gold.withValues(alpha: .28),
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(fontFamily: 'Cairo', fontSize: 12, fontWeight: FontWeight.w600, color: scheme.onSurface),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: scheme.outlineVariant)),
        enabledBorder:
            OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: scheme.outlineVariant)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      chipTheme: base.chipTheme.copyWith(
        labelStyle: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w600, color: scheme.onSurface),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      segmentedButtonTheme: const SegmentedButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll(TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700)),
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }
}
