import 'package:flutter/material.dart';

abstract final class AppTypography {
  static TextTheme text(Color color) => TextTheme(
    displaySmall: TextStyle(
      fontSize: 34,
      height: 1.15,
      fontWeight: FontWeight.w700,
      letterSpacing: -1,
      color: color,
    ),
    headlineMedium: TextStyle(
      fontSize: 27,
      height: 1.25,
      fontWeight: FontWeight.w700,
      letterSpacing: -.65,
      color: color,
    ),
    headlineSmall: TextStyle(
      fontSize: 23,
      height: 1.3,
      fontWeight: FontWeight.w700,
      letterSpacing: -.4,
      color: color,
    ),
    titleLarge: TextStyle(
      fontSize: 20,
      height: 1.35,
      fontWeight: FontWeight.w600,
      letterSpacing: -.3,
      color: color,
    ),
    titleMedium: TextStyle(
      fontSize: 16,
      height: 1.4,
      fontWeight: FontWeight.w600,
      color: color,
    ),
    bodyLarge: TextStyle(fontSize: 16, height: 1.55, color: color),
    bodyMedium: TextStyle(fontSize: 14, height: 1.55, color: color),
    bodySmall: TextStyle(fontSize: 12, height: 1.5, color: color),
    labelLarge: TextStyle(
      fontSize: 15,
      height: 1.4,
      fontWeight: FontWeight.w600,
      color: color,
    ),
  ).apply(fontFamily: 'Inter', fontFamilyFallback: ['NotoSansArabic']);
}
