import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/app/utils/app_animations.dart';

class AppFabScope extends InheritedNotifier<ValueListenable<bool>> {
  const AppFabScope({
    super.key,
    required ValueListenable<bool> extended,
    required super.child,
  }) : super(notifier: extended);

  static bool isExtended(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<AppFabScope>()
          ?.notifier
          ?.value ??
      true;
}

class AppFab extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  final Object? heroTag;

  const AppFab({
    super.key,
    required this.label,
    required this.onPressed,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    final extended =
        AppFabScope.isExtended(context) &&
        MediaQuery.textScalerOf(context).scale(14) <= 19;
    return AnimatedSize(
      duration: AppAnimations.durationFor(context, AppAnimations.transition),
      curve: AppAnimations.curve,
      alignment: Alignment.centerRight,
      clipBehavior: Clip.none,
      child: FloatingActionButton.extended(
        heroTag: heroTag ?? label,
        tooltip: extended ? null : label,
        isExtended: extended,
        onPressed: onPressed,
        icon: const Icon(Icons.add_rounded),
        label: Text(label),
      ),
    );
  }
}

class AppFabClearance extends StatelessWidget {
  const AppFabClearance({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(height: 56);
}
