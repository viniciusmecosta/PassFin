import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/app/config/app_theme.dart';
import 'package:passfin/core/design_system/widgets/app_sheet.dart';
import 'package:passfin/features/category/widgets/color_picker_widget.dart';

void main() {
  testWidgets('returns the adjusted color without overflow at 320px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Color? selected;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => selected = await showAppSheet<Color>(
              context: context,
              builder: (_) =>
                  const ColorPickerWidget(initialColor: Color(0xFFFF0000)),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    final hue = tester.widget<Slider>(find.byType(Slider).first);
    hue.onChanged!(1 / 3);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Selecionar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Selecionar'));
    await tester.pumpAndSettle();
    expect(selected, const Color(0xFF00FF00));
  });
}
