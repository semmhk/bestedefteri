import 'package:flutter/material.dart';

class AppColors {
  static const Color background = Color(0xFF100F0E);
  static const Color surface = Color(0xFF1A1817);
  static const Color border = Color(0xFF2A2622);
  static const Color text = Color(0xFFF4F1EA);
  static const Color textSecondary = Color(0xFF8B847B);
  static const Color textMuted = Color(0xFF5F594F);
  static const Color accent = Color(0xFFFFB224);
  static const Color accentDark = Color(0xFF1A1200);
  static const Color error = Color(0xFFE53935);
}

class AppTheme {
  static ThemeData get darkTheme {
    return ThemeData.dark().copyWith(
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: const ColorScheme.dark(
        surface: AppColors.surface,
        primary: AppColors.accent,
        onPrimary: AppColors.accentDark,
        onSurface: AppColors.text,
      ),
      cardColor: AppColors.surface,
      dividerColor: AppColors.border,
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontFamily: 'Archivo',
          fontSize: 28,
          fontWeight: FontWeight.w700,
          color: AppColors.text,
        ),
        headlineMedium: TextStyle(
          fontFamily: 'Archivo',
          fontSize: 22,
          fontWeight: FontWeight.w600,
          color: AppColors.text,
        ),
        bodyLarge: TextStyle(
          fontFamily: 'Archivo',
          fontSize: 16,
          fontWeight: FontWeight.w400,
          color: AppColors.text,
        ),
        bodyMedium: TextStyle(
          fontFamily: 'Archivo',
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: AppColors.textSecondary,
        ),
        bodySmall: TextStyle(
          fontFamily: 'Archivo',
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: AppColors.textMuted,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: 'Archivo',
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: AppColors.text,
        ),
      ),
    );
  }
}
