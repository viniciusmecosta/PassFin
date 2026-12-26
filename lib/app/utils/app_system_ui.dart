import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

class AppSystemUi {
  static SystemUiOverlayStyle overlayFor(Brightness brightness) {
    final icons = brightness == Brightness.dark
        ? Brightness.light
        : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarBrightness: brightness,
      statusBarIconBrightness: icons,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: icons,
      systemNavigationBarContrastEnforced: true,
    );
  }

  static Widget builder(BuildContext context, Widget? child) =>
      AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayFor(Theme.of(context).brightness),
        child: child ?? const SizedBox.shrink(),
      );
}
