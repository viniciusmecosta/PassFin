import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/design_system/widgets/app_discard_dialog.dart';

void main() {
  testWidgets('returns true only when the user discards', (tester) async {
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                result = await confirmDiscardChanges(context),
            child: const Text('go'),
          ),
        ),
      ),
    );
    for (final (label, expected) in [
      ('Continuar editando', false),
      ('Descartar', true),
    ]) {
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(result, expected);
    }
  });
}
