import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.lightBackground,
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        onPrimary: AppColors.onPrimary,
        surface: AppColors.lightSurface,
        onSurface: AppColors.textLightPrimary,
        error: AppColors.errorLight,
        outline: AppColors.lightOutline,
      ),
      textTheme: TextTheme(
        displayLarge: GoogleFonts.manrope(color: AppColors.textLightPrimary, fontWeight: FontWeight.w800),
        displayMedium: GoogleFonts.manrope(color: AppColors.textLightPrimary, fontWeight: FontWeight.w700),
        bodyLarge: GoogleFonts.plusJakartaSans(color: AppColors.textLightPrimary),
        bodyMedium: GoogleFonts.plusJakartaSans(color: AppColors.textLightSecondary),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.lightBackground,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.textLightPrimary),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.lightSurfaceContainer,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textLightSecondary,
      ),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.darkBackground,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.primary,
        onPrimary: AppColors.onPrimary,
        surface: AppColors.darkSurface,
        onSurface: AppColors.textDarkPrimary,
        error: AppColors.error,
        outline: AppColors.darkOutline,
      ),
      textTheme: TextTheme(
        displayLarge: GoogleFonts.manrope(color: AppColors.textDarkPrimary, fontWeight: FontWeight.w800),
        displayMedium: GoogleFonts.manrope(color: AppColors.textDarkPrimary, fontWeight: FontWeight.w700),
        bodyLarge: GoogleFonts.plusJakartaSans(color: AppColors.textDarkPrimary),
        bodyMedium: GoogleFonts.plusJakartaSans(color: AppColors.textDarkSecondary),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.darkBackground,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.textDarkPrimary),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.darkSurfaceContainer,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textDarkSecondary,
      ),
    );
  }
}

