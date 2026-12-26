import 'package:material_ui/material_ui.dart';
import 'package:passfin/app/utils/app_system_ui.dart';
import 'package:passfin/core/design_system/borders/app_borders.dart';
import 'package:passfin/core/design_system/colors/app_colors.dart';
import 'package:passfin/core/design_system/colors/app_contrast.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/theme/app_semantic_colors.dart';
import 'package:passfin/core/design_system/typography/app_typography.dart';

class AppTheme {
  static const double spaceS = AppSpacing.xs;
  static const double spaceM = AppSpacing.md;
  static const double spaceXL = AppSpacing.xl;

  static const double defaultPadding = AppSpacing.md;

  static const double radiusL = AppBorders.radiusL;

  static const Color primary = AppColors.primary;

  static const Color surface = AppColors.surfaceLight;
  static const Color surfaceContainerHighest =
      AppColors.surfaceContainerHighestLight;
  static const Color onSurface = AppColors.onSurfaceLight;

  static final List<Color> chartColors = AppColors.chartColors;

  static ThemeData getTheme({required bool isDark, int? colorValue}) {
    return _buildTheme(isDark: isDark, colorValue: colorValue);
  }

  static ThemeData get lightTheme => _buildTheme(isDark: false);

  static ThemeData get darkTheme => _buildTheme(isDark: true);

  static Color effectivePrimary({required bool isDark, int? colorValue}) {
    final chosen = colorValue == null
        ? (isDark ? AppColors.primaryDark : AppColors.primary)
        : Color(colorValue);
    return AppContrast.accentOnSurface(
      chosen,
      isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
      isDark: isDark,
    );
  }

  static ThemeData _buildTheme({required bool isDark, int? colorValue}) {
    final textTheme = AppTypography.getTextTheme(isDark: isDark);

    final backgroundColor = isDark
        ? AppColors.backgroundDark
        : AppColors.backgroundLight;
    final surfaceColor = isDark
        ? AppColors.surfaceDark
        : AppColors.surfaceLight;
    final primaryColor = effectivePrimary(
      isDark: isDark,
      colorValue: colorValue,
    );
    final onPrimaryColor = AppContrast.foregroundOn(primaryColor);
    final filledPrimaryColor = AppContrast.primaryWithWhiteText(primaryColor);
    final onSurfaceColor = isDark
        ? AppColors.onSurfaceDark
        : AppColors.onSurfaceLight;
    final onSurfaceVariantColor = isDark
        ? AppColors.onSurfaceVariantDark
        : AppColors.onSurfaceVariantLight;
    final surfaceContainerHighestColor = isDark
        ? AppColors.surfaceContainerHighestDark
        : AppColors.surfaceContainerHighestLight;
    final errorColor = isDark ? AppColors.errorDark : AppColors.error;
    final outlineColor = onSurfaceVariantColor.withValues(
      alpha: isDark ? 0.50 : 0.70,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: backgroundColor,
      primaryColor: primaryColor,
      extensions: [
        isDark ? AppSemanticColors.dark() : AppSemanticColors.light(),
      ],
      colorScheme: ColorScheme(
        brightness: isDark ? Brightness.dark : Brightness.light,
        primary: primaryColor,
        onPrimary: onPrimaryColor,
        primaryContainer: Color.alphaBlend(
          primaryColor.withValues(alpha: 0.10),
          surfaceColor,
        ),
        onPrimaryContainer: onSurfaceColor,
        secondaryContainer: surfaceContainerHighestColor,
        onSecondaryContainer: onSurfaceColor,
        secondary: AppColors.secondary,
        onSecondary: Colors.black,
        tertiary: AppColors.tertiary,
        onTertiary: Colors.black,
        error: errorColor,
        onError: isDark ? Colors.black : Colors.white,
        errorContainer: isDark
            ? const Color(0xFF7F1D1D)
            : const Color(0xFFFEE2E2),
        onErrorContainer: isDark
            ? const Color(0xFFFECACA)
            : const Color(0xFF7F1D1D),
        surface: surfaceColor,
        onSurface: onSurfaceColor,
        surfaceContainerLowest: backgroundColor,
        surfaceContainerLow: surfaceColor,
        surfaceContainer: surfaceColor,
        surfaceContainerHigh: surfaceContainerHighestColor,
        surfaceContainerHighest: surfaceContainerHighestColor,
        surfaceTint: Colors.transparent,
        onSurfaceVariant: onSurfaceVariantColor,
        outline: outlineColor,
        outlineVariant: onSurfaceVariantColor.withValues(alpha: 0.15),
        shadow: (isDark ? Colors.black : onSurfaceColor).withAlpha(
          (255 * (isDark ? 0.2 : 0.03)).round(),
        ),
      ),
      textTheme: textTheme,
      popupMenuTheme: PopupMenuThemeData(
        color: surfaceColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: AppBorders.borderRadiusM),
        elevation: 3,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: surfaceColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: AppBorders.borderRadiusXL),
        headerBackgroundColor: surfaceContainerHighestColor,
        headerForegroundColor: onSurfaceColor,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: surfaceColor,
        indicatorColor: primaryColor.withValues(alpha: 0.12),
        selectedIconTheme: IconThemeData(color: primaryColor),
        unselectedIconTheme: IconThemeData(color: onSurfaceVariantColor),
        selectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          color: primaryColor,
        ),
        unselectedLabelTextStyle: textTheme.labelMedium,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceColor,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(AppSpacing.lg),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
        shape: RoundedRectangleBorder(borderRadius: AppBorders.borderRadiusXL),
      ),
      segmentedButtonTheme: const SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: WidgetStatePropertyAll(Size(48, 48)),
          visualDensity: VisualDensity.standard,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        showDragHandle: true,
        clipBehavior: Clip.antiAlias,
        dragHandleColor: onSurfaceVariantColor.withValues(alpha: 0.4),
        backgroundColor: surfaceColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: AppBorders.borderRadiusVerticalXL,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceColor,
        selectedColor: primaryColor.withValues(alpha: 0.14),
        side: BorderSide(color: primaryColor.withValues(alpha: 0.12)),
        shape: const StadiumBorder(),
        labelStyle: textTheme.labelLarge,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0.0,
        centerTitle: false,
        iconTheme: IconThemeData(color: onSurfaceColor),
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        systemOverlayStyle: AppSystemUi.overlayFor(
          isDark ? Brightness.dark : Brightness.light,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: filledPrimaryColor,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          shape: RoundedRectangleBorder(borderRadius: AppBorders.borderRadiusM),
          textStyle: textTheme.titleMedium,
          elevation: 0,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: filledPrimaryColor,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: AppBorders.borderRadiusM),
          textStyle: textTheme.titleMedium,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: filledPrimaryColor,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: AppBorders.borderRadiusM),
        elevation: 3,
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: onSurfaceColor,
          side: BorderSide(color: outlineColor),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          shape: RoundedRectangleBorder(borderRadius: AppBorders.borderRadiusM),
          textStyle: textTheme.titleMedium,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaryColor,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          shape: RoundedRectangleBorder(borderRadius: AppBorders.borderRadiusM),
          textStyle: textTheme.titleMedium,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceColor,
        border: OutlineInputBorder(
          borderRadius: AppBorders.borderRadiusM,
          borderSide: BorderSide(color: outlineColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppBorders.borderRadiusM,
          borderSide: BorderSide(color: outlineColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppBorders.borderRadiusM,
          borderSide: BorderSide(color: primaryColor, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppBorders.borderRadiusM,
          borderSide: BorderSide(color: errorColor, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: AppBorders.borderRadiusM,
          borderSide: BorderSide(color: errorColor, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 20,
        ),
        constraints: const BoxConstraints(minHeight: 60),
        helperMaxLines: 3,
        errorMaxLines: 3,
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: onSurfaceVariantColor,
        ),
        floatingLabelStyle: textTheme.bodyMedium?.copyWith(color: primaryColor),
        hintStyle: textTheme.bodyMedium?.copyWith(color: onSurfaceVariantColor),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shadowColor: primaryColor.withValues(alpha: 0.08),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: AppBorders.borderRadiusL),
        color: surfaceColor,
        margin: EdgeInsets.zero,
      ),
      dividerTheme: DividerThemeData(
        color: onSurfaceVariantColor.withAlpha((255 * 0.15).round()),
        thickness: 1,
        space: AppSpacing.md,
      ),
    );
  }
}
