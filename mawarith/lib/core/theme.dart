import 'package:flutter/material.dart';

/// Deep court green with a parchment gold accent.
class AppColors {
  static const indigo = Color(0xFF1E5A46);
  static const indigoDeep = Color(0xFF123B2E);
  static const gold = Color(0xFFC9A04E);
  static const goldSoft = Color(0xFFF4EAD2);
  static const paper = Color(0xFFF6F4EE);
  static const ink = Color(0xFF1A2420);
  static const night = Color(0xFF0B1A15);
  static const nightSurface = Color(0xFF11231C);
  static const nightHigh = Color(0xFF193128);
  static const nightInk = Color(0xFFE8F0EC);
  static const calm = Color(0xFF2E7D8C);
  static const warn = Color(0xFFC0582B);
  /// Distinct colours for heirs in the share bar.
  static const parts = [Color(0xFF1E5A46), Color(0xFFC9A04E), Color(0xFF3F8F7A), Color(0xFFB5652B), Color(0xFF5C6BC0), Color(0xFF8E5A9B), Color(0xFF2E7D8C), Color(0xFFD27D8E), Color(0xFF7A8B3C), Color(0xFF9C6644)];
  static Color part(int i) => parts[i % parts.length];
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
      surfaceContainerHighest: const Color(0xFFE4E1D6),
      surfaceContainerHigh: const Color(0xFFECE9DF),
      surfaceContainer: const Color(0xFFF1EEE5),
      surfaceContainerLow: const Color(0xFFFBFAF6),
      outlineVariant: const Color(0xFFDFDACB),
    );
    return _base(scheme, AppColors.paper);
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.indigo, brightness: Brightness.dark).copyWith(
      primary: const Color(0xFF8FD3B6),
      onPrimary: const Color(0xFF00382A),
      secondary: AppColors.gold,
      onSecondary: AppColors.ink,
      surface: AppColors.nightSurface,
      onSurface: AppColors.nightInk,
      surfaceContainerHighest: const Color(0xFF22403A),
      surfaceContainerHigh: AppColors.nightHigh,
      surfaceContainer: const Color(0xFF152C24),
      surfaceContainerLow: const Color(0xFF0E1E18),
      outlineVariant: const Color(0xFF274238),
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
