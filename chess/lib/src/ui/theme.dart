import 'package:flutter/material.dart';

abstract final class RegaliaColors {
  static const ink = Color(0xFF09100E);
  static const surface = Color(0xFF111B18);
  static const raised = Color(0xFF192622);
  static const ivory = Color(0xFFF1EBDD);
  static const muted = Color(0xFF9CA9A3);
  static const brass = Color(0xFFD7A94B);
  static const emerald = Color(0xFF2E7D62);
  static const danger = Color(0xFFCE6B5D);
  static const lightSquare = Color(0xFFD8CDB4);
  static const darkSquare = Color(0xFF49695E);
}

ThemeData regaliaTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: RegaliaColors.brass,
    brightness: Brightness.dark,
    surface: RegaliaColors.surface,
    primary: RegaliaColors.brass,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: RegaliaColors.ink,
    useMaterial3: true,
    fontFamily: 'Georgia',
    textTheme: const TextTheme(
      displayLarge: TextStyle(
        fontSize: 48,
        height: .95,
        fontWeight: FontWeight.w600,
      ),
      headlineLarge: TextStyle(
        fontSize: 32,
        height: 1.05,
        fontWeight: FontWeight.w600,
      ),
      headlineMedium: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
      titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      bodyLarge: TextStyle(fontFamily: 'Arial', fontSize: 16, height: 1.45),
      bodyMedium: TextStyle(fontFamily: 'Arial', fontSize: 14, height: 1.4),
      labelLarge: TextStyle(
        fontFamily: 'Arial',
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
    ).apply(bodyColor: RegaliaColors.ivory, displayColor: RegaliaColors.ivory),
    cardTheme: CardThemeData(
      color: RegaliaColors.surface,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFF263833)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: RegaliaColors.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(48, 54),
        backgroundColor: RegaliaColors.brass,
        foregroundColor: RegaliaColors.ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
          fontFamily: 'Arial',
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );
}
