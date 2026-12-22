import 'package:flutter/material.dart';

class AppTheme {
  static const emerald = Color(0xFF35D07F);
  static const amber = Color(0xFFFFB547);
  static const obsidian = Color(0xFF0A1015);
  static const slate = Color(0xFF111A21);
  static const surface = Color(0xFF162129);
  static const muted = Color(0xFF91A1AB);

  static ThemeData get dark {
    final scheme = const ColorScheme.dark(
      brightness: Brightness.dark,
      primary: emerald,
      onPrimary: Color(0xFF062014),
      secondary: amber,
      onSecondary: Color(0xFF211300),
      surface: slate,
      onSurface: Color(0xFFF2F7F5),
      error: Color(0xFFFF6B6B),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: obsidian,
      fontFamily: 'sans-serif',
      dividerColor: const Color(0xFF26343D),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
        titleLarge: TextStyle(fontWeight: FontWeight.w800),
        titleMedium: TextStyle(fontWeight: FontWeight.w700),
        bodyMedium: TextStyle(color: Color(0xFFD7E0DC)),
        labelMedium: TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF26343D)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF0D151A),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF26343D)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF26343D)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: emerald),
        ),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: emerald,
        inactiveTrackColor: Color(0xFF34434C),
        thumbColor: emerald,
        overlayColor: Color(0x2535D07F),
      ),
    );
  }
}
