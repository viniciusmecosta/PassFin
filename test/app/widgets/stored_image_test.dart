import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/app/widgets/stored_image.dart';

void main() {
  testWidgets('shows the fallback for missing or malformed sources', (
    tester,
  ) async {
    for (final source in [
      null,
      '',
      'não é base64!',
      'data:image/png;base64,%',
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: StoredImage(
            source: source,
            size: 48,
            fallback: const Icon(Icons.store_outlined),
          ),
        ),
      );
      expect(find.byIcon(Icons.store_outlined), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });
}
