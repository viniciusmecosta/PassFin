import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/design_system/borders/app_borders.dart';

class AppSurfaces {
  static BoxDecoration panel(BuildContext context) => BoxDecoration(
    color: Theme.of(context).colorScheme.surface,
    borderRadius: AppBorders.borderRadiusL,
  );
}
