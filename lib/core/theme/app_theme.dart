import 'package:flutter/material.dart';

class AppTheme {
  AppTheme._();

  static const Color gold       = Color(0xFFFFD700);
  static const Color goldDark   = Color(0xFFB8860B);
  static const Color purple     = Color(0xFF6C3483);
  static const Color purpleLight= Color(0xFF9B59B6);
  static const Color bg         = Color(0xFF0F0A1A);
  static const Color bg2        = Color(0xFF1A0A2E);
  static const Color surface    = Color(0xFF1A1035);
  static const Color surface2   = Color(0xFF2D1B4E);
  static const Color danger     = Color(0xFFE74C3C);
  static const Color success    = Color(0xFF27AE60);
  static const Color info       = Color(0xFF3498DB);

  static ThemeData get dark => ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: bg,
    colorScheme: const ColorScheme.dark(
      primary:   gold,
      secondary: purple,
      surface:   surface,
      error:     danger,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: bg2,
      elevation: 0,
      iconTheme: IconThemeData(color: Colors.white),
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: gold,
        foregroundColor: Colors.black,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        textStyle: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 15,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: surface2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: surface2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: gold, width: 1.5),
      ),
      hintStyle: const TextStyle(color: Color(0xFF6A5F80)),
      labelStyle: const TextStyle(color: Color(0xFFB0A0C8)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: bg2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: surface2),
      ),
    ),
  );
}
