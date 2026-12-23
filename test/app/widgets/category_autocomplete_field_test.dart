import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/app/widgets/category_autocomplete_field.dart';

void main() {
  testWidgets('keyboard next keeps the typed text over a suggestion', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    String? submitted;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: CategoryAutocompleteField(
              label: 'Título',
              controller: controller,
              optionsBuilder: (_) => const ['Uber Eats'],
              onSelected: (value) => controller.text = value,
              textInputAction: TextInputAction.next,
              onFieldSubmitted: (value) => submitted = value,
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextFormField), 'Uber');
    await tester.pumpAndSettle();
    expect(find.text('Uber Eats'), findsOneWidget);

    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();

    expect(controller.text, 'Uber');
    expect(submitted, 'Uber');
  });
}
