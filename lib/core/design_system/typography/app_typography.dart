import 'dart:io';

import 'package:passfin/core/design_system/colors/app_colors.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTypography {
  static const _tabularFigures = [FontFeature.tabularFigures()];

  static TextTheme getTextTheme({required bool isDark}) {
    final baseTheme = isDark
        ? ThemeData.dark().textTheme
        : ThemeData.light().textTheme;
    final textColor = isDark
        ? AppColors.onSurfaceDark
        : AppColors.onSurfaceLight;
    final variantColor = isDark
        ? AppColors.onSurfaceVariantDark
        : AppColors.onSurfaceVariantLight;

    final isTestEnv = Platform.environment.containsKey('FLUTTER_TEST');
    final base = baseTheme;

    final styled = base.copyWith(
      displayLarge: TextStyle(
        fontFeatures: _tabularFigures,
        fontWeight: FontWeight.w800,
        color: textColor,
        fontSize: 36,
        letterSpacing: -1.0,
      ),
      displayMedium: TextStyle(
        fontFeatures: _tabularFigures,
        fontWeight: FontWeight.w800,
        color: textColor,
        fontSize: 30,
        letterSpacing: -0.8,
      ),
      displaySmall: TextStyle(
        fontFeatures: _tabularFigures,
        fontWeight: FontWeight.w700,
        color: textColor,
        fontSize: 26,
        letterSpacing: -0.6,
      ),
      headlineLarge: TextStyle(
        fontFeatures: _tabularFigures,
        fontWeight: FontWeight.w700,
        color: textColor,
        fontSize: 22,
        letterSpacing: -0.5,
      ),
      headlineMedium: TextStyle(
        fontFeatures: _tabularFigures,
        fontWeight: FontWeight.w700,
        color: textColor,
        fontSize: 20,
        letterSpacing: -0.4,
      ),
      headlineSmall: TextStyle(
        fontFeatures: _tabularFigures,
        fontWeight: FontWeight.w600,
        color: textColor,
        fontSize: 18,
        letterSpacing: -0.3,
      ),
      titleLarge: TextStyle(
        fontFeatures: _tabularFigures,
        fontWeight: FontWeight.w600,
        color: textColor,
        fontSize: 18,
        letterSpacing: -0.2,
      ),
      titleMedium: TextStyle(
        fontFeatures: _tabularFigures,
        fontWeight: FontWeight.w600,
        color: textColor,
        fontSize: 16,
        letterSpacing: -0.1,
      ),
      titleSmall: TextStyle(
        fontFeatures: _tabularFigures,
        fontWeight: FontWeight.w600,
        color: textColor,
        fontSize: 14,
      ),
      bodyLarge: TextStyle(
        fontFeatures: _tabularFigures,
        color: textColor,
        fontSize: 16,
        height: 1.5,
        fontWeight: FontWeight.w400,
      ),
      bodyMedium: TextStyle(
        fontFeatures: _tabularFigures,
        color: textColor,
        fontSize: 14,
        height: 1.5,
        fontWeight: FontWeight.w400,
      ),
      bodySmall: TextStyle(
        fontFeatures: _tabularFigures,
        color: variantColor,
        fontSize: 12,
        height: 1.4,
        fontWeight: FontWeight.w400,
      ),
      labelLarge: TextStyle(
        fontFeatures: _tabularFigures,
        color: textColor,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      labelMedium: TextStyle(
        fontFeatures: _tabularFigures,
        color: variantColor,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
      labelSmall: TextStyle(
        fontFeatures: _tabularFigures,
        color: variantColor,
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
    );
    return isTestEnv
        ? styled.apply(fontFamily: 'Inter')
        : GoogleFonts.interTextTheme(styled);
  }
}
