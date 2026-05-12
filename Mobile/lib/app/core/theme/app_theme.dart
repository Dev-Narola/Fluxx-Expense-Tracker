import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../values/app_colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get light {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.lightBackground,
      extensions: <ThemeExtension<dynamic>>[AppComponentTheme.light],
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        onPrimary: AppColors.onPrimary,
        surface: AppColors.lightSurface,
        onSurface: AppColors.textLightPrimary,
        error: AppColors.errorLight,
        outline: AppColors.lightOutline,
      ),
      textTheme: TextTheme(
        displayLarge: GoogleFonts.manrope(
          color: AppColors.textLightPrimary,
          fontWeight: FontWeight.w800,
        ),
        displayMedium: GoogleFonts.manrope(
          color: AppColors.textLightPrimary,
          fontWeight: FontWeight.w700,
        ),
        bodyLarge: GoogleFonts.plusJakartaSans(
          color: AppColors.textLightPrimary,
        ),
        bodyMedium: GoogleFonts.plusJakartaSans(
          color: AppColors.textLightSecondary,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.lightBackground,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.textLightPrimary),
        titleTextStyle: TextStyle(
          color: AppColors.textLightPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.lightSurfaceContainer,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textLightSecondary,
      ),
    );
  }

  static ThemeData get dark {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.darkBackground,
      extensions: <ThemeExtension<dynamic>>[AppComponentTheme.dark],
      colorScheme: const ColorScheme.dark(
        primary: AppColors.primary,
        onPrimary: AppColors.onPrimary,
        surface: AppColors.darkSurface,
        onSurface: AppColors.textDarkPrimary,
        error: AppColors.error,
        outline: AppColors.darkOutline,
      ),
      textTheme: TextTheme(
        displayLarge: GoogleFonts.manrope(
          color: AppColors.textDarkPrimary,
          fontWeight: FontWeight.w800,
        ),
        displayMedium: GoogleFonts.manrope(
          color: AppColors.textDarkPrimary,
          fontWeight: FontWeight.w700,
        ),
        bodyLarge: GoogleFonts.plusJakartaSans(
          color: AppColors.textDarkPrimary,
        ),
        bodyMedium: GoogleFonts.plusJakartaSans(
          color: AppColors.textDarkSecondary,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.darkBackground,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.textDarkPrimary),
        titleTextStyle: TextStyle(
          color: AppColors.textDarkPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.darkSurfaceContainer,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textDarkSecondary,
      ),
    );
  }
}

@immutable
class AppComponentTheme extends ThemeExtension<AppComponentTheme> {
  final BorderRadiusGeometry buttonRadius;
  final EdgeInsetsGeometry buttonPadding;
  final EdgeInsetsGeometry compactButtonPadding;
  final double buttonHeight;
  final double loaderSize;
  final double loaderStrokeWidth;
  final Color primaryButtonBackground;
  final Color primaryButtonForeground;
  final Color primaryButtonDisabledBackground;
  final Color primaryButtonDisabledForeground;
  final Color secondaryButtonBackground;
  final Color secondaryButtonForeground;
  final Color secondaryButtonBorder;
  final Color dangerButtonBackground;
  final Color dangerButtonForeground;
  final Color dangerButtonDisabledBackground;
  final Color dangerButtonDisabledForeground;
  final TextStyle buttonTextStyle;
  final TextStyle compactButtonTextStyle;
  final TextStyle dangerButtonTextStyle;

  const AppComponentTheme({
    required this.buttonRadius,
    required this.buttonPadding,
    required this.compactButtonPadding,
    required this.buttonHeight,
    required this.loaderSize,
    required this.loaderStrokeWidth,
    required this.primaryButtonBackground,
    required this.primaryButtonForeground,
    required this.primaryButtonDisabledBackground,
    required this.primaryButtonDisabledForeground,
    required this.secondaryButtonBackground,
    required this.secondaryButtonForeground,
    required this.secondaryButtonBorder,
    required this.dangerButtonBackground,
    required this.dangerButtonForeground,
    required this.dangerButtonDisabledBackground,
    required this.dangerButtonDisabledForeground,
    required this.buttonTextStyle,
    required this.compactButtonTextStyle,
    required this.dangerButtonTextStyle,
  });

  static final light = AppComponentTheme(
    buttonRadius: BorderRadius.circular(16),
    buttonPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    compactButtonPadding: const EdgeInsets.symmetric(
      horizontal: 18,
      vertical: 12,
    ),
    buttonHeight: 56,
    loaderSize: 22,
    loaderStrokeWidth: 2.4,
    primaryButtonBackground: AppColors.primary,
    primaryButtonForeground: AppColors.onPrimary,
    primaryButtonDisabledBackground: AppColors.lightSurfaceContainerHigh,
    primaryButtonDisabledForeground: AppColors.textLightSecondary,
    secondaryButtonBackground: AppColors.lightSurface,
    secondaryButtonForeground: AppColors.textLightPrimary,
    secondaryButtonBorder: AppColors.lightOutline,
    dangerButtonBackground: AppColors.errorLight,
    dangerButtonForeground: AppColors.lightSurface,
    dangerButtonDisabledBackground: AppColors.lightSurfaceContainerHigh,
    dangerButtonDisabledForeground: AppColors.textLightSecondary,
    buttonTextStyle: GoogleFonts.plusJakartaSans(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.4,
    ),
    compactButtonTextStyle: GoogleFonts.plusJakartaSans(
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
    dangerButtonTextStyle: GoogleFonts.plusJakartaSans(
      fontSize: 14,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.4,
    ),
  );

  static final dark = AppComponentTheme(
    buttonRadius: BorderRadius.circular(16),
    buttonPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    compactButtonPadding: const EdgeInsets.symmetric(
      horizontal: 18,
      vertical: 12,
    ),
    buttonHeight: 56,
    loaderSize: 22,
    loaderStrokeWidth: 2.4,
    primaryButtonBackground: AppColors.primary,
    primaryButtonForeground: AppColors.onPrimary,
    primaryButtonDisabledBackground: AppColors.darkSurfaceContainerHigh,
    primaryButtonDisabledForeground: AppColors.textDarkSecondary,
    secondaryButtonBackground: AppColors.darkSurfaceContainer,
    secondaryButtonForeground: AppColors.textDarkPrimary,
    secondaryButtonBorder: AppColors.darkOutline,
    dangerButtonBackground: AppColors.error,
    dangerButtonForeground: AppColors.onPrimary,
    dangerButtonDisabledBackground: AppColors.darkSurfaceContainerHigh,
    dangerButtonDisabledForeground: AppColors.textDarkSecondary,
    buttonTextStyle: GoogleFonts.plusJakartaSans(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.4,
    ),
    compactButtonTextStyle: GoogleFonts.plusJakartaSans(
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
    dangerButtonTextStyle: GoogleFonts.plusJakartaSans(
      fontSize: 14,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.4,
    ),
  );

  @override
  AppComponentTheme copyWith({
    BorderRadiusGeometry? buttonRadius,
    EdgeInsetsGeometry? buttonPadding,
    EdgeInsetsGeometry? compactButtonPadding,
    double? buttonHeight,
    double? loaderSize,
    double? loaderStrokeWidth,
    Color? primaryButtonBackground,
    Color? primaryButtonForeground,
    Color? primaryButtonDisabledBackground,
    Color? primaryButtonDisabledForeground,
    Color? secondaryButtonBackground,
    Color? secondaryButtonForeground,
    Color? secondaryButtonBorder,
    Color? dangerButtonBackground,
    Color? dangerButtonForeground,
    Color? dangerButtonDisabledBackground,
    Color? dangerButtonDisabledForeground,
    TextStyle? buttonTextStyle,
    TextStyle? compactButtonTextStyle,
    TextStyle? dangerButtonTextStyle,
  }) {
    return AppComponentTheme(
      buttonRadius: buttonRadius ?? this.buttonRadius,
      buttonPadding: buttonPadding ?? this.buttonPadding,
      compactButtonPadding: compactButtonPadding ?? this.compactButtonPadding,
      buttonHeight: buttonHeight ?? this.buttonHeight,
      loaderSize: loaderSize ?? this.loaderSize,
      loaderStrokeWidth: loaderStrokeWidth ?? this.loaderStrokeWidth,
      primaryButtonBackground:
          primaryButtonBackground ?? this.primaryButtonBackground,
      primaryButtonForeground:
          primaryButtonForeground ?? this.primaryButtonForeground,
      primaryButtonDisabledBackground:
          primaryButtonDisabledBackground ??
          this.primaryButtonDisabledBackground,
      primaryButtonDisabledForeground:
          primaryButtonDisabledForeground ??
          this.primaryButtonDisabledForeground,
      secondaryButtonBackground:
          secondaryButtonBackground ?? this.secondaryButtonBackground,
      secondaryButtonForeground:
          secondaryButtonForeground ?? this.secondaryButtonForeground,
      secondaryButtonBorder:
          secondaryButtonBorder ?? this.secondaryButtonBorder,
      dangerButtonBackground:
          dangerButtonBackground ?? this.dangerButtonBackground,
      dangerButtonForeground:
          dangerButtonForeground ?? this.dangerButtonForeground,
      dangerButtonDisabledBackground:
          dangerButtonDisabledBackground ?? this.dangerButtonDisabledBackground,
      dangerButtonDisabledForeground:
          dangerButtonDisabledForeground ?? this.dangerButtonDisabledForeground,
      buttonTextStyle: buttonTextStyle ?? this.buttonTextStyle,
      compactButtonTextStyle:
          compactButtonTextStyle ?? this.compactButtonTextStyle,
      dangerButtonTextStyle:
          dangerButtonTextStyle ?? this.dangerButtonTextStyle,
    );
  }

  @override
  AppComponentTheme lerp(
    covariant ThemeExtension<AppComponentTheme>? other,
    double t,
  ) {
    if (other is! AppComponentTheme) {
      return this;
    }

    return AppComponentTheme(
      buttonRadius:
          BorderRadiusGeometry.lerp(buttonRadius, other.buttonRadius, t) ??
          buttonRadius,
      buttonPadding:
          EdgeInsetsGeometry.lerp(buttonPadding, other.buttonPadding, t) ??
          buttonPadding,
      compactButtonPadding:
          EdgeInsetsGeometry.lerp(
            compactButtonPadding,
            other.compactButtonPadding,
            t,
          ) ??
          compactButtonPadding,
      buttonHeight:
          lerpDouble(buttonHeight, other.buttonHeight, t) ?? buttonHeight,
      loaderSize: lerpDouble(loaderSize, other.loaderSize, t) ?? loaderSize,
      loaderStrokeWidth:
          lerpDouble(loaderStrokeWidth, other.loaderStrokeWidth, t) ??
          loaderStrokeWidth,
      primaryButtonBackground:
          Color.lerp(
            primaryButtonBackground,
            other.primaryButtonBackground,
            t,
          ) ??
          primaryButtonBackground,
      primaryButtonForeground:
          Color.lerp(
            primaryButtonForeground,
            other.primaryButtonForeground,
            t,
          ) ??
          primaryButtonForeground,
      primaryButtonDisabledBackground:
          Color.lerp(
            primaryButtonDisabledBackground,
            other.primaryButtonDisabledBackground,
            t,
          ) ??
          primaryButtonDisabledBackground,
      primaryButtonDisabledForeground:
          Color.lerp(
            primaryButtonDisabledForeground,
            other.primaryButtonDisabledForeground,
            t,
          ) ??
          primaryButtonDisabledForeground,
      secondaryButtonBackground:
          Color.lerp(
            secondaryButtonBackground,
            other.secondaryButtonBackground,
            t,
          ) ??
          secondaryButtonBackground,
      secondaryButtonForeground:
          Color.lerp(
            secondaryButtonForeground,
            other.secondaryButtonForeground,
            t,
          ) ??
          secondaryButtonForeground,
      secondaryButtonBorder:
          Color.lerp(secondaryButtonBorder, other.secondaryButtonBorder, t) ??
          secondaryButtonBorder,
      dangerButtonBackground:
          Color.lerp(dangerButtonBackground, other.dangerButtonBackground, t) ??
          dangerButtonBackground,
      dangerButtonForeground:
          Color.lerp(dangerButtonForeground, other.dangerButtonForeground, t) ??
          dangerButtonForeground,
      dangerButtonDisabledBackground:
          Color.lerp(
            dangerButtonDisabledBackground,
            other.dangerButtonDisabledBackground,
            t,
          ) ??
          dangerButtonDisabledBackground,
      dangerButtonDisabledForeground:
          Color.lerp(
            dangerButtonDisabledForeground,
            other.dangerButtonDisabledForeground,
            t,
          ) ??
          dangerButtonDisabledForeground,
      buttonTextStyle:
          TextStyle.lerp(buttonTextStyle, other.buttonTextStyle, t) ??
          buttonTextStyle,
      compactButtonTextStyle:
          TextStyle.lerp(
            compactButtonTextStyle,
            other.compactButtonTextStyle,
            t,
          ) ??
          compactButtonTextStyle,
      dangerButtonTextStyle:
          TextStyle.lerp(
            dangerButtonTextStyle,
            other.dangerButtonTextStyle,
            t,
          ) ??
          dangerButtonTextStyle,
    );
  }
}
