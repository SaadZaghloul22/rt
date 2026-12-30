import 'package:flutter/material.dart';

import '../ear/match.dart';

const quranFont = 'AmiriQuran';
const _ui = 'Plex';

/// Colors with a meaning in this app, beside the usual scheme.
class Tones extends ThemeExtension<Tones> {
  const Tones({required this.hidden, required this.near, required this.nearBg, required this.bad, required this.badBg, required this.good});
  final Color hidden, near, nearBg, bad, badBg, good;

  static const light = Tones(
    hidden: Color(0xFFD5E1E0), near: Color(0xFF835300), nearBg: Color(0xFFFCEBC9), //
    bad: Color(0xFFA9221D), badBg: Color(0xFFFBE1DE), good: Color(0xFF1C7050),
  );
  static const dark = Tones(
    hidden: Color(0xFF27393A), near: Color(0xFFF3C56C), nearBg: Color(0xFF3B2E12), //
    bad: Color(0xFFFFA098), badBg: Color(0xFF46211E), good: Color(0xFF7FD3A8),
  );
  static Tones of(BuildContext c) => Theme.of(c).extension<Tones>()!;

  (Color?, Color?) word(Mark m) => switch (m) {
        Mark.near => (near, nearBg),
        Mark.bad || Mark.miss => (bad, badBg),
        _ => (null, null),
      };

  @override
  Tones copyWith() => this;
  @override
  Tones lerp(Tones? other, double t) => t < .5 || other == null ? this : other;
}

class AppTheme {
  static const _petrol = Color(0xFF0F5C63);

  static ThemeData light() => _base(
        ColorScheme.fromSeed(seedColor: _petrol).copyWith(
          primary: _petrol,
          onPrimary: Colors.white,
          primaryContainer: const Color(0xFFD3E8E8),
          onPrimaryContainer: const Color(0xFF0B3F44),
          surface: Colors.white,
          onSurface: const Color(0xFF14211F),
          onSurfaceVariant: const Color(0xFF52625F),
          surfaceContainerLow: const Color(0xFFF7FAF9),
          surfaceContainer: const Color(0xFFEEF3F2),
          outlineVariant: const Color(0xFFD8E2E0),
        ),
        const Color(0xFFF1F5F4),
        Tones.light,
      );

  static ThemeData dark() => _base(
        ColorScheme.fromSeed(seedColor: _petrol, brightness: Brightness.dark).copyWith(
          primary: const Color(0xFF83D2D0),
          onPrimary: const Color(0xFF06302F),
          primaryContainer: const Color(0xFF1C4447),
          onPrimaryContainer: const Color(0xFFD0EEEC),
          surface: const Color(0xFF16211F),
          onSurface: const Color(0xFFE8F0EE),
          onSurfaceVariant: const Color(0xFFA5B6B2),
          surfaceContainerLow: const Color(0xFF121B1A),
          surfaceContainer: const Color(0xFF1D2A28),
          outlineVariant: const Color(0xFF2B3B38),
        ),
        const Color(0xFF0D1514),
        Tones.dark,
      );

  static ThemeData _base(ColorScheme s, Color bg, Tones tones) {
    TextStyle t(double size, FontWeight w, [double h = 1.5]) => TextStyle(fontFamily: _ui, fontSize: size, fontWeight: w, height: h, color: s.onSurface);
    const round = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14)));
    return ThemeData(
      useMaterial3: true,
      colorScheme: s,
      fontFamily: _ui,
      scaffoldBackgroundColor: bg,
      extensions: [tones],
      textTheme: TextTheme(
        headlineSmall: t(25, FontWeight.w700, 1.35),
        titleLarge: t(20, FontWeight.w700, 1.4),
        titleMedium: t(17, FontWeight.w600, 1.45),
        bodyLarge: t(17, FontWeight.w400, 1.6),
        bodyMedium: t(15.5, FontWeight.w400, 1.6),
        bodySmall: t(14, FontWeight.w400, 1.5).copyWith(color: s.onSurfaceVariant),
        labelLarge: t(16, FontWeight.w600, 1.3),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: s.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: t(21, FontWeight.w700, 1.3),
      ),
      cardTheme: CardThemeData(
        color: s.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: s.outlineVariant)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(64, 54), shape: round, textStyle: const TextStyle(fontFamily: _ui, fontSize: 17, fontWeight: FontWeight.w600)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 54),
          shape: round,
          side: BorderSide(color: s.outlineVariant),
          backgroundColor: s.surface,
          textStyle: const TextStyle(fontFamily: _ui, fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48), textStyle: const TextStyle(fontFamily: _ui, fontSize: 16, fontWeight: FontWeight.w600)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: s.surface,
        indicatorColor: s.primaryContainer,
        height: 70,
        labelTextStyle: WidgetStatePropertyAll(t(13, FontWeight.w600, 1.2)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: s.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: s.outlineVariant)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: s.outlineVariant)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          textStyle: const WidgetStatePropertyAll(TextStyle(fontFamily: _ui, fontSize: 15, fontWeight: FontWeight.w600)),
          side: WidgetStatePropertyAll(BorderSide(color: s.outlineVariant)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, contentTextStyle: TextStyle(fontFamily: _ui, fontSize: 15, color: s.onInverseSurface)),
      dividerTheme: DividerThemeData(color: s.outlineVariant, space: 1),
    );
  }
}
