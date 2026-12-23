import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/design_system/colors/app_contrast.dart';

class AppIconBadge extends StatelessWidget {
  final IconData icon;
  final double size;
  final Color? color;
  final BorderRadius? borderRadius;

  const AppIconBadge(
    this.icon, {
    super.key,
    this.size = 48,
    this.color,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = color ?? theme.colorScheme.primary;
    final background = Color.alphaBlend(
      accent.withValues(alpha: 0.12),
      theme.colorScheme.surface,
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        shape: borderRadius == null ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: borderRadius,
      ),
      child: Icon(
        icon,
        size: size / 2,
        color: AppContrast.accentOnSurface(
          accent,
          background,
          isDark: theme.brightness == Brightness.dark,
        ),
      ),
    );
  }
}
