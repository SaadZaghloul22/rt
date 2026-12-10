import 'package:flutter/material.dart';

/// Deep night indigo with a warm gold accent.
class AppColors {
  static const indigo = Color(0xFF2E3380);
  static const indigoDeep = Color(0xFF1B1E52);
  static const gold = Color(0xFFC9A04E);
  static const goldSoft = Color(0xFFF4EAD2);
  static const paper = Color(0xFFF7F5EF);
  static const ink = Color(0xFF1B1C2A);
  static const night = Color(0xFF10122B);
  static const nightSurface = Color(0xFF171A3A);
  static const nightHigh = Color(0xFF20244A);
  static const nightInk = Color(0xFFECEBF4);
  static const good = Color(0xFF2E8B57);
  static const warn = Color(0xFFC0582B);
}

class AppTheme {
  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.indigo, brightness: Brightness.light).copyWith(
      primary: AppColors.indigo,
      onPrimary: Colors.white,
      secondary: AppColors.gold,
      onSecondary: AppColors.ink,
      surface: Colors.white,
      onSurface: AppColors.ink,
      surfaceContainerHighest: const Color(0xFFE3E2EC),
      surfaceContainerHigh: const Color(0xFFEBEAF1),
      surfaceContainer: const Color(0xFFF1F0F5),
      surfaceContainerLow: const Color(0xFFFBFAF8),
      outlineVariant: const Color(0xFFDDDAE6),
    );
    return _base(scheme, AppColors.paper);
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.indigo, brightness: Brightness.dark).copyWith(
      primary: const Color(0xFFB9BDF5),
      onPrimary: const Color(0xFF1B1E52),
      secondary: AppColors.gold,
      onSecondary: AppColors.ink,
      surface: AppColors.nightSurface,
      onSurface: AppColors.nightInk,
      surfaceContainerHighest: const Color(0xFF2A2E5A),
      surfaceContainerHigh: AppColors.nightHigh,
      surfaceContainer: const Color(0xFF1A1D40),
      surfaceContainerLow: const Color(0xFF131531),
      outlineVariant: const Color(0xFF2E3260),
    );
    return _base(scheme, AppColors.night);
  }

  static ThemeData _base(ColorScheme scheme, Color bg) {
    final base = ThemeData(colorScheme: scheme, useMaterial3: true, fontFamily: 'Cairo', fontFamilyFallback: const ['NotoColorEmoji']);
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
          textStyle: WidgetStatePropertyAll(TextStyle(fontFamily: 'Cairo', fontFamilyFallback: ['NotoColorEmoji'], fontWeight: FontWeight.w700)),
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }
}
