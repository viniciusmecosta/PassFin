import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/app/config/app_theme.dart';
import 'package:passfin/core/design_system/colors/app_contrast.dart';
import 'package:passfin/core/services/snackbar_service.dart';

void main() {
  testWidgets('undo snackbar is readable and times out after 6s', (
    tester,
  ) async {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => SnackbarService.showUndoSnackbar(
                  context,
                  message: 'Excluído',
                  onUndo: () {},
                ),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      final bar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(
        AppContrast.ratio(Colors.white, bar.backgroundColor!),
        greaterThanOrEqualTo(4.5),
      );
      await tester.pump(const Duration(seconds: 5));
      expect(find.byType(SnackBar), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
    }
  });
}
