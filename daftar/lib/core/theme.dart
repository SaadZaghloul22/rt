import 'package:flutter/material.dart';

/// Ink blue on warm paper, with amber for highlights; red for money owed, green for money in.
class AppColors {
  static const ink = Color(0xFF1E4E8C);
  static const inkDeep = Color(0xFF14325E);
  static const amber = Color(0xFFE8A33D);
  static const amberSoft = Color(0xFFFBEBD0);
  static const paper = Color(0xFFF7F5F0);
  static const text = Color(0xFF1A2230);
  static const night = Color(0xFF0D1626);
  static const nightSurface = Color(0xFF142035);
  static const nightHigh = Color(0xFF1B2A44);
  static const nightText = Color(0xFFE6ECF5);
  static const owed = Color(0xFFC2412D);
  static const owedNight = Color(0xFFFF8A75);
  static const paid = Color(0xFF1E8A57);
  static const paidNight = Color(0xFF6FD3A0);

  static Color debt(BuildContext c) => Theme.of(c).brightness == Brightness.dark ? owedNight : owed;
  static Color pay(BuildContext c) => Theme.of(c).brightness == Brightness.dark ? paidNight : paid;
}

class AppTheme {
  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.ink, brightness: Brightness.light).copyWith(
      primary: AppColors.ink,
      onPrimary: Colors.white,
      secondary: AppColors.amber,
      onSecondary: AppColors.text,
      surface: Colors.white,
      onSurface: AppColors.text,
      surfaceContainerHighest: const Color(0xFFE3E1DA),
      surfaceContainerHigh: const Color(0xFFEBE9E2),
      surfaceContainer: const Color(0xFFF0EEE8),
      surfaceContainerLow: const Color(0xFFFBFAF7),
      outlineVariant: const Color(0xFFDDD9CE),
      error: AppColors.owed,
    );
    return _base(scheme, AppColors.paper);
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.ink, brightness: Brightness.dark).copyWith(
      primary: const Color(0xFF9DC2F5),
      onPrimary: const Color(0xFF0B2A52),
      secondary: AppColors.amber,
      onSecondary: AppColors.text,
      surface: AppColors.nightSurface,
      onSurface: AppColors.nightText,
      surfaceContainerHighest: const Color(0xFF26375A),
      surfaceContainerHigh: AppColors.nightHigh,
      surfaceContainer: const Color(0xFF17243C),
      surfaceContainerLow: const Color(0xFF111C2E),
      outlineVariant: const Color(0xFF2A3A57),
      error: AppColors.owedNight,
    );
    return _base(scheme, AppColors.night);
  }

  static ThemeData _base(ColorScheme scheme, Color bg) {
    final base = ThemeData(colorScheme: scheme, useMaterial3: true, fontFamily: 'Cairo');
    final radius = BorderRadius.circular(16);
    return base.copyWith(
      scaffoldBackgroundColor: bg,
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: TextStyle(fontFamily: 'Cairo', fontSize: 20, fontWeight: FontWeight.w700, color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: scheme.outlineVariant)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: scheme.outlineVariant)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: scheme.outlineVariant)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: scheme.primary, width: 1.6)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 14.5, fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        labelStyle: TextStyle(fontFamily: 'Cairo', fontSize: 13.5, fontWeight: FontWeight.w600, color: scheme.onSurface),
        secondaryLabelStyle: TextStyle(fontFamily: 'Cairo', fontSize: 13.5, fontWeight: FontWeight.w700, color: scheme.onSecondaryContainer),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        extendedTextStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 15, fontWeight: FontWeight.w700),
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
      listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 16)),
    );
  }
}
