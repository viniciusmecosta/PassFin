import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/app/config/app_theme.dart';
import 'package:passfin/core/design_system/widgets/app_confirm_dialog.dart';
import 'package:passfin/core/design_system/widgets/app_fab.dart';
import 'package:passfin/core/design_system/widgets/app_form_page_body.dart';
import 'package:passfin/core/design_system/widgets/app_sheet.dart';
import 'package:passfin/core/services/snackbar_service.dart';

void smallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget app(Widget home, {double scale = 1}) => MaterialApp(
  theme: AppTheme.lightTheme,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: home,
);

Widget opener(void Function(BuildContext) open) => Scaffold(
  body: Builder(
    builder: (context) =>
        TextButton(onPressed: () => open(context), child: const Text('go')),
  ),
);

void main() {
  testWidgets('sheet keeps the focused field and footer above the keyboard', (
    tester,
  ) async {
    smallPhone(tester);
    await tester.pumpWidget(
      app(
        scale: 2,
        opener(
          (context) => showAppSheet<void>(
            context: context,
            builder: (_) => AppSheet(
              title: 'Adicionar à meta',
              subtitle: 'Reserva de emergência',
              footer: FilledButton(
                onPressed: () {},
                child: const Text('Salvar'),
              ),
              child: const Column(children: [TextField(), TextField()]),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(TextField).last);
    await tester.tap(find.byType(TextField).last);
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(TextField).last.hitTestable(), findsOneWidget);
    expect(tester.getRect(find.byType(TextField).last).bottom, lessThan(308));
    expect(find.text('Salvar').hitTestable(), findsOneWidget);
    expect(tester.getRect(find.text('Salvar')).bottom, lessThan(308));
  });

  testWidgets('destructive confirmation uses error colors and fails closed', (
    tester,
  ) async {
    bool? result;
    await tester.pumpWidget(
      app(
        opener(
          (context) async => result = await showAppConfirmDialog(
            context,
            title: 'Excluir?',
            message: 'Sem volta.',
            confirmLabel: 'Excluir',
            destructive: true,
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    final style = tester.widget<FilledButton>(find.byType(FilledButton)).style!;
    final colors = AppTheme.lightTheme.colorScheme;
    expect(style.backgroundColor!.resolve({}), colors.error);
    expect(style.foregroundColor!.resolve({}), colors.onError);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });

  testWidgets('form page hides the action only while typing with little room', (
    tester,
  ) async {
    smallPhone(tester);
    await tester.pumpWidget(
      app(
        Scaffold(
          appBar: AppBar(),
          body: AppFormPageBody(
            form: ListView(children: const [TextField()]),
            action: FilledButton(onPressed: () {}, child: const Text('Salvar')),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'abc');
    tester.view.viewInsets = const FakeViewPadding(bottom: 150);
    await tester.pumpAndSettle();
    expect(find.text('Salvar'), findsOneWidget);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(find.text('Salvar'), findsNothing);
    expect(find.text('abc'), findsOneWidget);
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(find.text('Salvar'), findsOneWidget);
  });

  for (final (name, shell) in [('main shell', true), ('own page', false)]) {
    testWidgets('snackbar clears the FAB in the $name', (tester) async {
      smallPhone(tester);
      final page = Scaffold(
        floatingActionButton: AppFab(onPressed: () {}, label: 'Novo'),
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => SnackbarService.showError(context, 'Falhou.'),
            child: const Text('go'),
          ),
        ),
      );
      await tester.pumpWidget(
        app(
          shell
              ? Scaffold(
                  floatingActionButton: const AppFabClearance(),
                  body: page,
                  bottomNavigationBar: NavigationBar(
                    destinations: const [
                      NavigationDestination(icon: Icon(Icons.home), label: 'A'),
                      NavigationDestination(icon: Icon(Icons.key), label: 'B'),
                    ],
                  ),
                )
              : page,
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      final bar = tester.getRect(
        find
            .descendant(
              of: find.byType(SnackBar),
              matching: find.byType(Material),
            )
            .first,
      );
      final fab = tester.getRect(find.byType(AppFab));
      expect(bar.overlaps(fab), isFalse);
      expect(fab.top - bar.bottom, lessThanOrEqualTo(24));
      if (shell) {
        expect(
          bar.overlaps(tester.getRect(find.byType(NavigationBar))),
          isFalse,
        );
      }
    });
  }
}
