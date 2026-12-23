import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passfin/app/config/app_theme.dart';
import 'package:passfin/app/utils/app_animations.dart';

void main() {
  group('AppAnimations Reduced Motion & Tokens', () {
    testWidgets('shared durations become immediate under reduced motion', (
      tester,
    ) async {
      Duration? duration;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Builder(
              builder: (context) {
                duration = AppAnimations.durationFor(
                  context,
                  AppAnimations.major,
                );
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      expect(duration, Duration.zero);
    });

    testWidgets('respects disableAnimations and returns child directly', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Builder(
              builder: (context) {
                return AppAnimations.fadeInFromBottom(
                  const Text('Test Child'),
                  context: context,
                );
              },
            ),
          ),
        ),
      );

      expect(find.text('Test Child'), findsOneWidget);
      expect(find.byType(Animate), findsNothing);
    });

    testWidgets('animates child when disableAnimations is false', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: false),
            child: Builder(
              builder: (context) {
                return AppAnimations.fadeInFromBottom(
                  const Text('Animated Child'),
                  context: context,
                );
              },
            ),
          ),
        ),
      );

      expect(find.text('Animated Child'), findsOneWidget);
      expect(find.byType(Animate), findsOneWidget);
      await tester.pumpAndSettle();
    });
  });
}
