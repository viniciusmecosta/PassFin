import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/design_system/widgets/app_skeleton_tile.dart';
import 'package:passfin/core/models/credential_model.dart';
import 'package:passfin/core/models/document_model.dart';
import 'package:passfin/core/models/expense_model.dart';
import 'package:passfin/core/models/supplier_model.dart';
import 'package:passfin/core/models/user_model.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/credentials/viewmodel/credential_viewmodel.dart';
import 'package:passfin/features/documents/viewmodel/document_viewmodel.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';
import 'package:passfin/features/search/repository/search_favorites_repository.dart';
import 'package:passfin/features/search/view/global_search_screen.dart';
import 'package:passfin/features/suppliers/viewmodel/supplier_viewmodel.dart';

import '../analysis/analysis_presentation_test.dart' show FakeAuthVM;

class _Expenses extends ChangeNotifier implements ExpenseViewModel {
  _Expenses({this.loading = false});

  final bool loading;

  @override
  bool get isLoading => loading;

  @override
  List<Expense> get allExpenses => loading
      ? []
      : [
          Expense(
            id: 'e',
            amount: 10,
            date: DateTime(2026),
            location: 'Mercado',
          ),
        ];

  @override
  void listenToExpenses(String userId) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Credentials extends ChangeNotifier implements CredentialViewModel {
  @override
  bool get isLoading => false;
  @override
  List<Credential> get allCredentials => [];
  @override
  void listenToCredentials(String userId) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Documents extends ChangeNotifier implements DocumentViewModel {
  @override
  bool get isLoading => false;
  @override
  List<Document> get allDocuments => [];
  @override
  void listenToDocuments(String userId) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Suppliers extends ChangeNotifier implements SupplierViewModel {
  @override
  bool get isLoading => false;
  @override
  List<Supplier> get allSuppliers => [];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _app({bool loading = false, Stream<Set<String>>? favorites}) =>
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        authViewModelProvider.overrideWith(
          (ref) => FakeAuthVM(
            mockUser: User(id: 'u', name: 'Teste', email: 't@t.com'),
          ),
        ),
        expenseViewModelProvider.overrideWith(
          (ref) => _Expenses(loading: loading),
        ),
        credentialViewModelProvider.overrideWith((ref) => _Credentials()),
        documentViewModelProvider.overrideWith((ref) => _Documents()),
        supplierViewModelProvider.overrideWith((ref) => _Suppliers()),
        searchFavoritesProvider('u')
            .overrideWith((ref) => favorites ?? Stream.value(<String>{})),
      ],
      child: const MaterialApp(home: GlobalSearchScreen()),
    );

void main() {
  testWidgets('loading sources show a skeleton, not an empty state', (
    tester,
  ) async {
    await tester.pumpWidget(_app(loading: true));
    await tester.pump();
    await tester.pump();
    expect(find.byType(AppSkeletonTile), findsWidgets);
    expect(find.text('Nenhum favorito'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('favorites failure does not hide search results', (tester) async {
    await tester.pumpWidget(_app(favorites: Stream.error(Exception('x'))));
    await tester.pumpAndSettle();
    expect(find.text('Não foi possível carregar os favoritos'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Mercado');
    await tester.pumpAndSettle();
    expect(find.text('Não foi possível carregar os favoritos'), findsNothing);
    expect(find.byType(ListTile), findsOneWidget);
  });
}
