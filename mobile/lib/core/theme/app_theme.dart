import 'package:flutter/material.dart';

class AppTheme {
  static const emerald = Color(0xFF35D07F);
  static const amber = Color(0xFFFFB547);
  static const danger = Color(0xFFFF6B6B);
  static const obsidian = Color(0xFF0A1015);
  static const slate = Color(0xFF111A21);
  static const surface = Color(0xFF162129);
  static const surfaceDeep = Color(0xFF0D151A);
  static const border = Color(0xFF26343D);
  static const muted = Color(0xFF9AB0BC);
  static const activeTint = Color(0xFF173125);
  static const activeBorder = Color(0xFF315744);

  static const tabularFigures = [FontFeature.tabularFigures()];

  static ThemeData get dark {
    final scheme = const ColorScheme.dark(
      brightness: Brightness.dark,
      primary: emerald,
      onPrimary: Color(0xFF062014),
      secondary: amber,
      onSecondary: Color(0xFF211300),
      surface: slate,
      onSurface: Color(0xFFF2F7F5),
      error: danger,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: obsidian,
      fontFamily: 'sans-serif',
      dividerColor: border,
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
          fontFeatures: tabularFigures,
        ),
        titleLarge: TextStyle(fontWeight: FontWeight.w800),
        titleMedium: TextStyle(fontWeight: FontWeight.w700),
        bodyMedium: TextStyle(color: Color(0xFFDCE5E1)),
        labelLarge: TextStyle(
          fontWeight: FontWeight.w700,
          fontFeatures: tabularFigures,
        ),
        labelMedium: TextStyle(fontFeatures: tabularFigures),
        labelSmall: TextStyle(fontFeatures: tabularFigures),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: border),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: emerald,
        side: const BorderSide(color: border),
        labelStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 13,
          fontFeatures: tabularFigures,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceDeep,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: emerald, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: danger, width: 1.5),
        ),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: emerald,
        inactiveTrackColor: Color(0xFF34434C),
        thumbColor: emerald,
        overlayColor: Color(0x2535D07F),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: obsidian,
        indicatorColor: activeTint,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w600,
            color: states.contains(WidgetState.selected) ? emerald : muted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? emerald : muted,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: const Color(0xFF1B2B34),
        contentTextStyle: const TextStyle(color: Color(0xFFF2F7F5)),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: border),
        ),
      ),
    );
  }
}
