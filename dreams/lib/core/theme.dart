import 'package:flutter/material.dart';

/// Night indigo with moon gold — calm, nocturnal, a little classical.
class AppColors {
  static const indigo = Color(0xFF231C5C);
  static const indigoDeep = Color(0xFF15113A);
  static const gold = Color(0xFFD9A441);
  static const goldSoft = Color(0xFFF6E7C4);
  static const paper = Color(0xFFF6F3EC);
  static const ink = Color(0xFF1C1830);
  static const night = Color(0xFF0E0B22);
  static const nightSurface = Color(0xFF17132F);
  static const nightHigh = Color(0xFF221D44);
  static const nightInk = Color(0xFFEDEAF7);
  static const calm = Color(0xFF2E8B74);
  static const warn = Color(0xFFB5652B);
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
      surfaceContainerHighest: const Color(0xFFE9E5DA),
      surfaceContainerHigh: const Color(0xFFEFEBE1),
      surfaceContainer: const Color(0xFFF2EFE7),
      surfaceContainerLow: const Color(0xFFFBFAF7),
      outlineVariant: const Color(0xFFE2DDD0),
    );
    return _base(scheme, AppColors.paper);
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.indigo, brightness: Brightness.dark).copyWith(
      primary: const Color(0xFFC3B8FF),
      onPrimary: const Color(0xFF1D1660),
      secondary: AppColors.gold,
      onSecondary: AppColors.ink,
      surface: AppColors.nightSurface,
      onSurface: AppColors.nightInk,
      surfaceContainerHighest: const Color(0xFF2B2554),
      surfaceContainerHigh: AppColors.nightHigh,
      surfaceContainer: const Color(0xFF1C1839),
      surfaceContainerLow: const Color(0xFF130F29),
      outlineVariant: const Color(0xFF2E2956),
    );
    return _base(scheme, AppColors.night);
  }

  static ThemeData _base(ColorScheme scheme, Color bg) {
    final base = ThemeData(colorScheme: scheme, useMaterial3: true, fontFamily: 'Cairo');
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
