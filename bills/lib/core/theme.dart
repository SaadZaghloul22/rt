import 'package:flutter/material.dart';

/// Night-grid navy with a meter-amber accent; slab colours run green → red like a bill.
class AppColors {
  static const indigo = Color(0xFF143A5C);
  static const indigoDeep = Color(0xFF0C2840);
  static const gold = Color(0xFFF2B01E);
  static const goldSoft = Color(0xFFFCEFC9);
  static const paper = Color(0xFFF4F6F8);
  static const ink = Color(0xFF14202B);
  static const night = Color(0xFF0A1622);
  static const nightSurface = Color(0xFF111F2D);
  static const nightHigh = Color(0xFF192A3B);
  static const nightInk = Color(0xFFE6EDF3);
  static const calm = Color(0xFF2E7D8C);
  static const warn = Color(0xFFC0582B);
  static const slabs = [Color(0xFF2E9E5B), Color(0xFF8DB33A), Color(0xFFE2B323), Color(0xFFEA8A28), Color(0xFFD9533B), Color(0xFFB23A48), Color(0xFF7D3C6E)];
  static Color slab(int i) => slabs[i.clamp(0, slabs.length - 1)];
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
      surfaceContainerHighest: const Color(0xFFE1E6EC),
      surfaceContainerHigh: const Color(0xFFE9EDF2),
      surfaceContainer: const Color(0xFFEEF1F5),
      surfaceContainerLow: const Color(0xFFFAFBFC),
      outlineVariant: const Color(0xFFDCE2E9),
    );
    return _base(scheme, AppColors.paper);
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.indigo, brightness: Brightness.dark).copyWith(
      primary: const Color(0xFF8CC4F2),
      onPrimary: const Color(0xFF0A2A44),
      secondary: AppColors.gold,
      onSecondary: AppColors.ink,
      surface: AppColors.nightSurface,
      onSurface: AppColors.nightInk,
      surfaceContainerHighest: const Color(0xFF223649),
      surfaceContainerHigh: AppColors.nightHigh,
      surfaceContainer: const Color(0xFF152536),
      surfaceContainerLow: const Color(0xFF0E1B28),
      outlineVariant: const Color(0xFF26394C),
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
          textStyle: WidgetStatePropertyAll(TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700)),
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }
}
