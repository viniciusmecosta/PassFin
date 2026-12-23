import 'package:material_ui/material_ui.dart';
import 'package:passfin/app/config/app_theme.dart';
import 'package:passfin/core/design_system/colors/app_contrast.dart';
import 'package:passfin/core/design_system/theme/app_semantic_colors.dart';

class SnackbarService {
  static const double _primaryActionClearance = 88;
  static const Duration _defaultDuration = Duration(seconds: 3);

  static void showSnackbar(
    BuildContext context,
    String message, {
    String? title,
    Color? backgroundColor,
    Color? textColor,
    SnackBarAction? action,
    Duration? duration,
  }) {
    final background = backgroundColor ?? Theme.of(context).colorScheme.primary;
    final foreground = textColor ?? AppContrast.foregroundOn(background);

    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          action: action,
          persist: false,
          duration: duration ?? _defaultDuration,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (title != null)
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: foreground,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: foreground,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          backgroundColor: background,
          behavior: SnackBarBehavior.floating,
          dismissDirection: DismissDirection.down,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusL),
          ),
          margin: const EdgeInsets.fromLTRB(
            AppTheme.spaceM,
            0,
            AppTheme.spaceM,
            _primaryActionClearance,
          ),
        ),
      );
  }

  static void showError(BuildContext context, String message, {String? title}) {
    showSnackbar(
      context,
      message,
      title: title,
      backgroundColor: Theme.of(context).colorScheme.error,
      textColor: Theme.of(context).colorScheme.onError,
    );
  }

  static void showSuccess(
    BuildContext context,
    String message, {
    String? title,
    SnackBarAction? action,
    Duration? duration,
  }) {
    showSnackbar(
      context,
      message,
      title: title,
      backgroundColor: AppContrast.primaryWithWhiteText(
        _semantic(context).success,
      ),
      textColor: Colors.white,
      action: action,
      duration: duration,
    );
  }

  static void showUndoSnackbar(
    BuildContext context, {
    required String message,
    required VoidCallback onUndo,
  }) {
    showSuccess(
      context,
      message,
      duration: const Duration(seconds: 6),
      action: SnackBarAction(
        label: 'Desfazer',
        textColor: Colors.white,
        onPressed: onUndo,
      ),
    );
  }

  static void showInfo(BuildContext context, String message, {String? title}) {
    showSnackbar(
      context,
      message,
      title: title,
      backgroundColor: AppContrast.primaryWithWhiteText(
        _semantic(context).info,
      ),
      textColor: Colors.white,
    );
  }

  static AppSemanticColors _semantic(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppSemanticColors>() ??
        (theme.brightness == Brightness.dark
            ? AppSemanticColors.dark()
            : AppSemanticColors.light());
  }
}
