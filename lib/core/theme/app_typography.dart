import 'package:flutter/material.dart';

/// Refined typographic scale with restrained weights and crisp optical tracking.
class AppTypography {
  AppTypography._();

  static TextTheme createTextTheme(
    Color primaryTextColor,
    Color secondaryTextColor,
  ) {
    return TextTheme(
      displayLarge: TextStyle(
        fontSize: 30.0,
        height: 36.0 / 30.0,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        color: primaryTextColor,
      ),
      headlineMedium: TextStyle(
        fontSize: 22.0,
        height: 28.0 / 22.0,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.4,
        color: primaryTextColor,
      ),
      titleLarge: TextStyle(
        fontSize: 18.0,
        height: 24.0 / 18.0,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
        color: primaryTextColor,
      ),
      titleMedium: TextStyle(
        fontSize: 15.5,
        height: 22.0 / 15.5,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: primaryTextColor,
      ),
      bodyMedium: TextStyle(
        fontSize: 14.0,
        height: 20.0 / 14.0,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.05,
        color: primaryTextColor,
      ),
      labelLarge: TextStyle(
        fontSize: 13.0,
        height: 18.0 / 13.0,
        fontWeight: FontWeight.w500,
        color: secondaryTextColor,
      ),
      bodySmall: TextStyle(
        fontSize: 12.0,
        height: 17.0 / 12.0,
        fontWeight: FontWeight.w400,
        color: secondaryTextColor,
      ),
      labelSmall: TextStyle(
        fontSize: 11.0,
        height: 15.0 / 11.0,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
        color: secondaryTextColor,
      ),
    );
  }
}
