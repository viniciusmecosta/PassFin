import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passfin/app/utils/app_scroll_behavior.dart';
import 'package:passfin/app/utils/navigation_utils.dart';
import 'package:passfin/core/services/app_lock_service.dart';
import 'package:passfin/features/auth/repository/auth_repository.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/main.dart';

class _FakeAuthRepository extends Fake implements AuthRepository {}

void main() {
  testWidgets('lock isolates back, focus and back gestures from the app', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    for (final name in ['home_widget', 'home_widget/updates']) {
      messenger.setMockMethodCallHandler(
        MethodChannel(name),
        (_) async => null,
      );
    }
    final platformCalls = <String>[];
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      platformCalls.add(call.method);
      return null;
    });
    final lock = AppLockService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLockServiceProvider.overrideWith((ref) => lock),
          authViewModelProvider.overrideWith(
            (ref) => AuthViewModel(
              authRepository: _FakeAuthRepository(),
              listenToAuthChanges: false,
            ),
          ),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pump();
    final focus = FocusNode();
    addTearDown(focus.dispose);
    NavigationUtils.push<void>(
      navigatorKey.currentContext!,
      Scaffold(body: TextField(focusNode: focus, autofocus: true)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final route =
        ModalRoute.of(tester.element(find.byType(TextField)))! as PageRoute;
    expect(focus.hasFocus, isTrue);
    expect(route.popGestureEnabled, isTrue);

    lock.lockApp();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(focus.hasFocus, isFalse);
    expect(route.popGestureEnabled, isFalse);
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    expect(platformCalls, contains('SystemNavigator.pop'));
    expect(route.isCurrent, isTrue);
  });

  for (final reduced in [false, true]) {
    testWidgets('pushed routes respect reduced motion: $reduced', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
            child: child!,
          ),
          home: const Scaffold(),
        ),
      );
      NavigationUtils.push<void>(
        tester.element(find.byType(Scaffold)),
        const Scaffold(body: Text('next')),
      );
      await tester.pump();
      final route =
          ModalRoute.of(tester.element(find.text('next', skipOffstage: false)))!
              as PageRoute;
      expect(route, isA<MaterialPageRoute<void>>());
      expect(route.transitionDuration == Duration.zero, reduced);
      await tester.pumpAndSettle();
    });
  }

  testWidgets('scroll physics follow the platform and always scroll', (
    tester,
  ) async {
    late ScrollPhysics physics;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: Builder(
          builder: (context) {
            physics = const AppScrollBehavior().getScrollPhysics(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(physics, isA<AlwaysScrollableScrollPhysics>());
    expect(physics.parent, isA<ClampingScrollPhysics>());
  });
}
