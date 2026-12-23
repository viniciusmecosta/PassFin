import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/design_system/widgets/app_fab.dart';
import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';

void main() {
  testWidgets('shrinks while reading down the list and expands on the way up', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: AppPageScaffold(
          body: ListView.builder(
            itemCount: 60,
            itemBuilder: (_, index) => ListTile(title: Text('Item $index')),
          ),
          floatingActionButton: AppFab(
            label: 'Novo item',
            onPressed: () => taps++,
          ),
        ),
      ),
    );
    final fab = find.byType(FloatingActionButton);
    final extendedWidth = tester.getSize(fab).width;

    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.getSize(fab).width, lessThan(extendedWidth));
    expect(tester.getSize(fab).width, greaterThanOrEqualTo(48));
    expect(find.byTooltip('Novo item'), findsOneWidget);
    await tester.tap(fab);
    expect(taps, 1);

    await tester.drag(find.byType(ListView), const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(tester.getSize(fab).width, extendedWidth);
  });
}
