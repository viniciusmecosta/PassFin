import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/design_system/widgets/app_fab.dart';

class AppPageScaffold extends StatefulWidget {
  final PreferredSizeWidget? appBar;
  final Widget? body;
  final double maxContentWidth;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final Widget? bottomNavigationBar;
  final Color? backgroundColor;
  final bool? resizeToAvoidBottomInset;

  const AppPageScaffold({
    super.key,
    this.appBar,
    this.body,
    this.maxContentWidth = 1200,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.bottomNavigationBar,
    this.backgroundColor,
    this.resizeToAvoidBottomInset,
  });

  @override
  State<AppPageScaffold> createState() => _AppPageScaffoldState();
}

class _AppPageScaffoldState extends State<AppPageScaffold> {
  final _fabExtended = ValueNotifier(true);

  @override
  void dispose() {
    _fabExtended.dispose();
    super.dispose();
  }

  bool _onUserScroll(UserScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    switch (notification.direction) {
      case ScrollDirection.reverse:
        _fabExtended.value = false;
      case ScrollDirection.forward:
        _fabExtended.value = true;
      case ScrollDirection.idle:
        break;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppFabScope(
      extended: _fabExtended,
      child: Scaffold(
        backgroundColor:
            widget.backgroundColor ?? theme.scaffoldBackgroundColor,
        appBar: widget.appBar,
        body: widget.body == null
            ? null
            : NotificationListener<UserScrollNotification>(
                onNotification: _onUserScroll,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: widget.maxContentWidth,
                    ),
                    child: SizedBox.expand(child: widget.body),
                  ),
                ),
              ),
        floatingActionButton:
            widget.floatingActionButton ?? const AppFabClearance(),
        floatingActionButtonLocation: widget.floatingActionButtonLocation,
        bottomNavigationBar: widget.bottomNavigationBar,
        resizeToAvoidBottomInset: widget.resizeToAvoidBottomInset,
      ),
    );
  }
}
