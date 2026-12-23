import 'package:material_ui/material_ui.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';

class AnimatedListItem extends StatelessWidget {
  final Widget child;
  final Animation<double> animation;

  const AnimatedListItem({
    super.key,
    required this.child,
    required this.animation,
  });

  @override
  Widget build(BuildContext context) {
    final effective = AppAnimations.isReducedMotion(context)
        ? const AlwaysStoppedAnimation<double>(1)
        : animation;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: FadeTransition(
        opacity: effective,
        child: SizeTransition(
          sizeFactor: effective.drive(CurveTween(curve: Curves.easeOut)),
          child: child,
        ),
      ),
    );
  }
}
