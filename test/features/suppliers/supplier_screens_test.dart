import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passfin/app/navigation/app_destination.dart';
import 'package:passfin/app/viewmodel/navigation_viewmodel.dart';
import 'package:passfin/core/design_system/widgets/app_text_field.dart';
import 'package:passfin/core/models/supplier_model.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/suppliers/view/add_supplier_screen.dart';
import 'package:passfin/features/suppliers/view/supplier_detail_screen.dart';
import 'package:passfin/features/suppliers/view/suppliers_screen.dart';
import 'package:passfin/features/suppliers/viewmodel/supplier_viewmodel.dart';

import 'supplier_test.dart' show FakeAuthViewModel, FakeSupplierViewModel;

final _supplier = Supplier(
  id: 's1',
  name: 'Fornecedor A',
  phoneNumber: '11987654321',
);

class _PendingViewModel extends FakeSupplierViewModel {
  int deletions = 0;

  @override
  Future<void> addSupplier({
    required String userId,
    required String name,
    String? representativeName,
    String? email,
    String? phoneNumber,
    String? photoPath,
    String? notes,
  }) => Completer<void>().future;

  @override
  Future<void> deleteSupplier(String userId, String supplierId) {
    deletions++;
    return Completer<void>().future;
  }
}

Future<void> _pump(
  WidgetTester tester,
  Widget home, [
  NavigationViewModel? navigation,
  SupplierViewModel? viewModel,
]) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authViewModelProvider.overrideWith((ref) => FakeAuthViewModel()),
        supplierViewModelProvider.overrideWith(
          (ref) => viewModel ?? FakeSupplierViewModel(suppliers: [_supplier]),
        ),
        if (navigation != null)
          navigationViewModelProvider.overrideWith((ref) => navigation),
      ],
      child: MaterialApp(home: home),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.descendant(
  of: find.widgetWithText(AppTextField, label),
  matching: find.byType(EditableText),
);

String _text(WidgetTester tester, String label) =>
    tester.widget<EditableText>(_field(label)).controller.text;

void main() {
  testWidgets('editing a saved phone keeps the other digits', (tester) async {
    await _pump(tester, SupplierDetailScreen(supplier: _supplier));
    await tester.tap(find.byTooltip('Editar'));
    await tester.pumpAndSettle();
    expect(_text(tester, 'Telefone / WhatsApp'), '(11) 98765-4321');

    await tester.enterText(_field('Telefone / WhatsApp'), '(11) 9876-5432');
    await tester.pump();
    expect(_text(tester, 'Telefone / WhatsApp'), '(11) 9876-5432');
  });

  testWidgets('supplier detail scrolls in view mode', (tester) async {
    tester.view.physicalSize = const Size(360, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pump(tester, SupplierDetailScreen(supplier: _supplier));

    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(0));
    expect(find.text('Escolher logo'), findsNothing);
  });

  testWidgets('supplier e-mail accepts plus tags and long domains', (
    tester,
  ) async {
    await _pump(tester, const AddSupplierScreen());
    final form = tester.state<FormState>(find.byType(Form));

    await tester.enterText(_field('Nome do fornecedor / loja *'), 'Loja');
    await tester.enterText(_field('E-mail'), 'nome+tag@loja.online');
    expect(form.validate(), isTrue);
    await tester.enterText(_field('E-mail'), 'nome@loja');
    expect(form.validate(), isFalse);
    await tester.enterText(_field('E-mail'), '');
    await tester.enterText(_field('Nome do fornecedor / loja *'), '   ');
    expect(form.validate(), isFalse);
  });

  testWidgets('an offline supplier save closes the form as queued', (
    tester,
  ) async {
    await _pump(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const AddSupplierScreen(),
              ),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
      null,
      _PendingViewModel(),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.enterText(_field('Nome do fornecedor / loja *'), 'Loja');
    await tester.tap(find.text('Salvar fornecedor'));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    expect(find.byType(AddSupplierScreen), findsNothing);
    expect(
      find.text(
        'Salvo neste aparelho. Será sincronizado quando houver conexão.',
      ),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('a double tap deletes a supplier once', (tester) async {
    final viewModel = _PendingViewModel();
    await _pump(
      tester,
      SupplierDetailScreen(supplier: _supplier),
      null,
      viewModel,
    );
    await tester.tap(find.byTooltip('Excluir'));
    await tester.tap(find.byTooltip('Excluir'));
    await tester.pump();

    expect(viewModel.deletions, 1);
  });

  testWidgets('system back closes the supplier search', (tester) async {
    final navigation = NavigationViewModel()
      ..updateSuppliersAvailability(true)
      ..navigateTo(AppDestination.suppliers);
    await _pump(tester, const SuppliersScreen(), navigation);
    await tester.tap(find.byTooltip('Buscar'));
    await tester.pumpAndSettle();
    expect(navigation.tabHandlesBack(AppDestination.suppliers), isTrue);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byTooltip('Buscar'), findsOneWidget);
    expect(navigation.tabHandlesBack(AppDestination.suppliers), isFalse);
  });
}
