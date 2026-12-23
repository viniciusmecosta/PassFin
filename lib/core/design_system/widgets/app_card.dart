import 'package:passfin/core/design_system/surfaces/app_surfaces.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/design_system/borders/app_borders.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.cardPadding),
    this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: AppSurfaces.panel(context).copyWith(color: color),
        child: InkWell(
          onTap: onTap,
          borderRadius: AppBorders.borderRadiusL,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}
