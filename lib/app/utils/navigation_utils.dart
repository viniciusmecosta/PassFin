import 'package:material_ui/material_ui.dart';
import 'package:passfin/app/utils/app_animations.dart';

class NavigationUtils {
  static Route<T> _buildRoute<T extends Object?>(
    BuildContext context,
    Widget page,
  ) => _AppPageRoute<T>(
    builder: (context) => page,
    reducedMotion: AppAnimations.isReducedMotion(context),
  );

  static Future<T?> push<T extends Object?>(BuildContext context, Widget page) {
    return Navigator.of(context).push<T>(_buildRoute<T>(context, page));
  }

  static Future<T?> pushReplacement<T extends Object?, TO extends Object?>(
    BuildContext context,
    Widget page, {
    TO? result,
  }) {
    return Navigator.of(context)
        .pushReplacement<T, TO>(_buildRoute<T>(context, page), result: result);
  }
}

class _AppPageRoute<T> extends MaterialPageRoute<T> {
  _AppPageRoute({required super.builder, required this.reducedMotion});

  final bool reducedMotion;

  @override
  Duration get transitionDuration =>
      reducedMotion ? Duration.zero : super.transitionDuration;

  @override
  Duration get reverseTransitionDuration =>
      reducedMotion ? Duration.zero : super.reverseTransitionDuration;

  /// The lock screen disables tickers on the navigator it covers; a predictive
  /// back or edge swipe must not pop a route underneath it.
  @override
  bool get popGestureEnabled =>
      super.popGestureEnabled &&
      TickerMode.getValuesNotifier(navigator!.context).value.enabled;
}
