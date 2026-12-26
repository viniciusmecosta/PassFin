import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passfin/app/navigation/app_destination.dart';
import 'package:passfin/app/view/lock_screen.dart';
import 'package:passfin/core/design_system/widgets/app_fab.dart';
import 'package:passfin/core/design_system/widgets/app_skeleton_tile.dart';
import 'package:passfin/core/models/credential_model.dart';
import 'package:passfin/core/models/document_model.dart';
import 'package:passfin/core/models/expense_category_model.dart';
import 'package:passfin/core/models/folder_model.dart';
import 'package:passfin/core/models/recurring_expense_model.dart';
import 'package:passfin/core/models/supplier_model.dart';
import 'package:passfin/core/security/vault_session.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/analysis/view/analysis_screen.dart';
import 'package:passfin/features/auth/view/login_screen.dart';
import 'package:passfin/features/auth/view/register_screen.dart';
import 'package:passfin/features/category/view/add_edit_category_screen.dart';
import 'package:passfin/features/category/view/categories_screen.dart';
import 'package:passfin/features/category/widgets/color_picker_widget.dart';
import 'package:passfin/features/category/widgets/icon_picker_widget.dart';
import 'package:passfin/features/credentials/view/add_credential_screen.dart';
import 'package:passfin/features/credentials/view/credential_detail_screen.dart';
import 'package:passfin/features/credentials/widgets/create_folder_dialog.dart';
import 'package:passfin/features/dashboard/widgets/dashboard_layout_editor.dart';
import 'package:passfin/features/dashboard/widgets/dashboard_skeleton.dart';
import 'package:passfin/features/documents/view/add_document_screen.dart';
import 'package:passfin/features/documents/view/document_detail_screen.dart';
import 'package:passfin/features/expenses/repository/expense_repository.dart';
import 'package:passfin/features/expenses/view/add_edit_recurring_expense_screen.dart';
import 'package:passfin/features/expenses/view/add_expense_screen.dart';
import 'package:passfin/features/expenses/view/recurring_expenses_screen.dart';
import 'package:passfin/features/expenses/widgets/expense_actions_popup_menu.dart';
import 'package:passfin/features/goals/model/savings_goal.dart';
import 'package:passfin/features/goals/view/savings_goals_screen.dart';
import 'package:passfin/features/search/view/global_search_screen.dart';
import 'package:passfin/features/suppliers/view/add_supplier_screen.dart';
import 'package:passfin/features/trash/repository/trash_repository.dart';
import 'package:passfin/features/trash/view/trash_screen.dart';
import 'package:passfin/features/user/view/edit_user_screen.dart';

import '../helpers/visual_fakes.dart';
import '../helpers/visual_harness.dart';

const phone = <Config>[
  (size: Size(390, 844), scale: 1.0, dark: false, insets: true),
  (size: Size(390, 844), scale: 1.0, dark: true, insets: true),
  (size: Size(320, 568), scale: 2.0, dark: false, insets: false),
];
const landscape = (
  size: Size(844, 390),
  scale: 1.0,
  dark: false,
  insets: false,
);

typedef Step = Future<void> Function(WidgetTester tester);

class Surface {
  const Surface(
    this.name, {
    this.build,
    this.tab,
    this.root = false,
    this.signedOut = false,
    this.open = const [],
    this.shows,
    this.action,
    this.fakes,
  });

  final String name;
  final Widget Function()? build;
  final AppDestination? tab;
  final bool root;
  final bool signedOut;
  final List<Step> open;
  final Object? shows;
  final String? action;
  final Fakes Function()? fakes;
}

Finder match(Object target) => switch (target) {
  Finder finder => finder,
  String text => find.textContaining(text),
  IconData icon => find.byIcon(icon),
  Type type => find.byType(type),
  _ => throw ArgumentError(target),
};

Future<void> reach(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isNotEmpty) return;
  for (final state in tester.stateList<ScrollableState>(
    find.byType(Scrollable),
  )) {
    final position = state.position;
    if (position.axis != Axis.vertical) continue;
    position.jumpTo(0);
    await tester.pump();
    while (finder.evaluate().isEmpty &&
        position.pixels < position.maxScrollExtent) {
      position.jumpTo(
        (position.pixels + 100).clamp(0, position.maxScrollExtent),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    if (finder.evaluate().isNotEmpty) return;
  }
}

Step tap(Object target) => (tester) async {
  final finder = match(target);
  await reach(tester, finder);
  await tester.ensureVisible(finder.first);
  await settle(tester);
  await tester.tap(finder.hitTestable().first);
  await settle(tester);
};

Step tip(String pattern) => tap(find.byTooltip(RegExp(pattern)));

Step type(String text) => (tester) async {
  await tester.enterText(find.byType(EditableText).first, text);
  await settle(tester);
};

Future<void> back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await settle(tester);
}

Step snack(void Function(BuildContext context) show) => (tester) async {
  show(tester.element(find.byType(AppFab).hitTestable().first));
  await settle(tester);
  final bar = tester.getRect(
    find
        .descendant(of: find.byType(SnackBar), matching: find.byType(Material))
        .first,
  );
  for (final type in [AppFab, NavigationBar]) {
    for (final element in find.byType(type).evaluate()) {
      final box = element.renderObject! as RenderBox;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      expect(
        bar.overlaps(rect.deflate(1)),
        isFalse,
        reason: 'snackbar $bar covers $type $rect',
      );
    }
  }
};

Widget goals() => const SavingsGoalsScreen();
Widget addExpense() => const AddExpenseScreen();

final goalMenu = tip('^Opções da meta');

final sheets = <Surface>[
  Surface(
    'month_picker',
    tab: AppDestination.expenses,
    open: [tap(Icons.arrow_drop_down_rounded)],
    shows: 'Selecione o período',
  ),
  Surface(
    'category_filter',
    tab: AppDestination.expenses,
    open: [tip('^Filtrar')],
    shows: BottomSheet,
  ),
  Surface(
    'category_picker',
    build: addExpense,
    open: [tap('Selecione uma categoria')],
    shows: 'Selecione uma categoria',
  ),
  Surface(
    'date_picker',
    build: addExpense,
    open: [tap(Icons.calendar_today_outlined)],
    shows: DatePickerDialog,
  ),
  Surface(
    'icon_picker',
    build: () => const AddEditCategoryScreen(),
    open: [tap('Alterar ícone')],
    shows: IconPickerWidget,
  ),
  Surface(
    'color_picker',
    build: () => const AddEditCategoryScreen(),
    open: [tap('Cor personalizada')],
    shows: ColorPickerWidget,
  ),
  Surface(
    'category_budget',
    build: () => const CategoriesScreen(),
    open: [tip('^Orçamento de')],
    shows: 'Limite mensal',
  ),
  Surface(
    'archive_category',
    build: () => AddEditCategoryScreen(category: categories[1]),
    open: [tip('^Arquivar categoria')],
    shows: 'Arquivar categoria?',
  ),
  Surface(
    'recurring_delete',
    build: () => AddEditRecurringExpenseScreen(expense: recurring.first),
    open: [tip('^Excluir recorrência')],
    shows: 'Apagar recorrência',
  ),
  Surface(
    'recurring_delete_all',
    build: () => AddEditRecurringExpenseScreen(expense: recurring.first),
    open: [tip('^Excluir recorrência'), tap('Apagar todas')],
    shows: 'Apagar todo o histórico?',
  ),
  Surface(
    'goal_create',
    build: goals,
    open: [tap(AppFab)],
    shows: 'Nome da meta',
  ),
  Surface('goal_menu', build: goals, open: [goalMenu], shows: 'Histórico'),
  Surface(
    'goal_edit',
    build: goals,
    open: [goalMenu, tap('Editar')],
    shows: 'Editar meta',
  ),
  Surface(
    'goal_history',
    build: goals,
    open: [goalMenu, tap('Histórico')],
    shows: 'Nenhuma movimentação',
  ),
  Surface(
    'goal_add',
    build: goals,
    open: [tap('Adicionar')],
    shows: 'Adicionar à meta',
  ),
  Surface(
    'goal_withdraw',
    build: goals,
    open: [tap('Retirar')],
    shows: 'Retirar da meta',
  ),
  Surface(
    'new_credential_sheet',
    tab: AppDestination.credentials,
    open: [tap(AppFab)],
    shows: 'Nova pasta',
  ),
  Surface(
    'create_folder',
    tab: AppDestination.credentials,
    open: [tap(AppFab), tap('Nova pasta')],
    shows: CreateFolderDialog,
  ),
  Surface(
    'folder_options',
    tab: AppDestination.credentials,
    open: [tip('^Opções da pasta')],
    shows: 'Excluir pasta',
  ),
  Surface(
    'credential_export_sheet',
    build: () =>
        CredentialDetailScreen(credential: credentialsWith(encrypt).first),
    open: [tip('^Exportar como imagem')],
    shows: 'Exportar com fundo claro',
  ),
  Surface(
    'sensitive_confirmation',
    tab: AppDestination.credentials,
    open: [tip('^Importar e exportar'), tap('Exportar para CSV')],
    shows: 'Exportar credenciais?',
  ),
  Surface(
    'credentials_menu',
    tab: AppDestination.credentials,
    open: [tip('^Importar e exportar')],
    shows: 'Exportar para PDF',
  ),
  Surface(
    'expenses_menu',
    tab: AppDestination.expenses,
    open: [tap(ExpenseActionsPopupMenu)],
    shows: 'Despesas recorrentes',
  ),
  Surface(
    'document_delete',
    build: () => DocumentDetailScreen(document: documents.first),
    open: [tip('^Mover documento')],
    shows: AlertDialog,
  ),
  Surface(
    'theme_color',
    tab: AppDestination.profile,
    open: [tap('Cor do tema')],
    shows: BottomSheet,
  ),
  Surface(
    'display_mode',
    tab: AppDestination.profile,
    open: [tap('Modo de exibição')],
    shows: BottomSheet,
  ),
  Surface(
    'drive_csv',
    tab: AppDestination.profile,
    open: [tap('Exportar planilhas CSV')],
    shows: 'Os arquivos vão',
  ),
  Surface(
    'layout_editor',
    tab: AppDestination.profile,
    open: [tap('Personalizar painel')],
    shows: DashboardLayoutEditor,
  ),
  Surface(
    'logout',
    tab: AppDestination.profile,
    open: [tap('Sair da conta')],
    shows: 'Sair da conta?',
  ),
  Surface(
    'discard_changes',
    build: addExpense,
    open: [type('123'), back],
    shows: 'Descartar alterações?',
  ),
  Surface(
    'trash_delete_forever',
    build: () => const TrashScreen(),
    open: [tip('^Ações de'), tap('Excluir definitivamente')],
    shows: 'Excluir para sempre?',
  ),
  Surface(
    'analysis_share',
    build: () => const AnalysisScreen(),
    open: [tip('^Exportar relatório')],
    shows: 'Exportar análise',
  ),
  Surface(
    'lock_sign_out',
    build: () => LockScreen(localAuthService: FakeLocalAuth()),
    root: true,
    open: [tap('Sair da conta')],
    shows: 'Sair da conta?',
  ),
  Surface(
    'snackbar_success',
    tab: AppDestination.expenses,
    open: [
      snack((c) => SnackbarService.showSuccess(c, 'Despesa salva: $longPlace')),
    ],
    shows: SnackBar,
  ),
  Surface(
    'snackbar_error',
    tab: AppDestination.expenses,
    open: [
      snack(
        (c) => SnackbarService.showError(
          c,
          'Não foi possível salvar o lançamento. Confira sua conexão.',
        ),
      ),
    ],
    shows: SnackBar,
  ),
  Surface(
    'snackbar_undo',
    tab: AppDestination.expenses,
    open: [
      snack(
        (c) => SnackbarService.showUndoSnackbar(
          c,
          message: 'Despesa recorrente excluída.',
          onUndo: () {},
        ),
      ),
    ],
    shows: 'Desfazer',
  ),
];

final keyboard = <Surface>[
  Surface('add_expense', build: addExpense, action: 'Salvar despesa'),
  Surface(
    'recurring_form',
    build: () => const AddEditRecurringExpenseScreen(),
    action: 'Salvar',
  ),
  Surface(
    'add_credential',
    build: () => const AddCredentialScreen(),
    action: 'Salvar credencial',
  ),
  Surface(
    'add_supplier',
    build: () => const AddSupplierScreen(),
    action: 'Salvar fornecedor',
  ),
  Surface(
    'add_document',
    build: () => const AddDocumentScreen(),
    action: 'Salvar',
  ),
  Surface(
    'edit_user_password',
    build: () => const EditUserScreen(),
    action: 'Salvar alterações',
  ),
  Surface(
    'register',
    build: () => const RegisterScreen(),
    signedOut: true,
    action: 'Criar conta',
  ),
  Surface(
    'login',
    build: () => const LoginScreen(),
    root: true,
    signedOut: true,
    action: 'Entrar',
  ),
  Surface('goal_dialog', build: goals, open: [tap(AppFab)], action: 'Salvar'),
  Surface(
    'budget_dialog',
    build: () => const CategoriesScreen(),
    open: [tip('^Orçamento de')],
    action: 'Salvar',
  ),
];

enum Mode { loading, empty, error }

Stream<T> source<T>(Mode mode, T empty) => switch (mode) {
  Mode.loading => StreamController<T>().stream,
  Mode.empty => Stream.value(empty),
  Mode.error => Stream<T>.error(StateError('offline')),
};

class StateExpenses extends FakeExpenseRepo {
  StateExpenses(this.mode);
  final Mode mode;

  @override
  Stream<ExpenseStreamSnapshot> getExpensesWithMetadataStream(String userId) =>
      source(
        mode,
        const ExpenseStreamSnapshot(
          expenses: [],
          isFromCache: false,
          hasPendingWrites: false,
        ),
      );
}

class StateRecurring extends FakeRecurringRepo {
  StateRecurring(this.mode);
  final Mode mode;

  @override
  Stream<List<RecurringExpense>> getRecurringExpensesStream(String userId) =>
      source(mode, const []);
}

class StateCategories extends FakeCategoryRepo {
  StateCategories(this.mode);
  final Mode mode;

  @override
  Future<List<ExpenseCategory>> getCategoriesForUser(String userId) =>
      switch (mode) {
        Mode.loading => Completer<List<ExpenseCategory>>().future,
        Mode.empty => Future.value([]),
        Mode.error => Future.error(StateError('offline')),
      };
}

class StateCredentials extends FakeCredentialRepo {
  StateCredentials(this.mode) : super(const []);
  final Mode mode;

  @override
  Stream<List<Credential>> getCredentialsStreamForUser(String userId) =>
      source(mode, const []);

  @override
  Stream<List<Folder>> getFoldersStreamForUser(String userId) =>
      source(mode, const []);
}

class StateSuppliers extends FakeSupplierRepo {
  StateSuppliers(this.mode);
  final Mode mode;

  @override
  Stream<List<Supplier>> getSuppliersStreamForUser(String userId) =>
      source(mode, <Supplier>[]);
}

class StateDocuments extends FakeDocumentRepo {
  StateDocuments(this.mode);
  final Mode mode;

  @override
  Stream<List<Document>> getDocumentsStream(String userId) =>
      source(mode, const []);
}

class StateTrash extends FakeTrashRepo {
  StateTrash(this.mode);
  final Mode mode;

  @override
  Stream<List<TrashEntry>> watch(String userId) => source(mode, const []);
}

class StateGoals extends FakeGoalsRepo {
  StateGoals(this.mode);
  final Mode mode;

  @override
  Stream<List<SavingsGoal>> watchGoals(String userId) => source(mode, const []);
}

class StateFavorites extends FakeFavoritesRepo {
  StateFavorites(this.mode);
  final Mode mode;

  @override
  Stream<Set<String>> watch(String userId) => source(mode, const {});
}

Fakes money(Mode mode) => Fakes()
  ..expense = StateExpenses(mode)
  ..recurring = StateRecurring(mode);

Surface state(
  String name,
  Fakes Function() fakes,
  Object shows, {
  AppDestination? tab,
  Widget Function()? build,
}) => Surface(name, tab: tab, build: build, fakes: fakes, shows: shows);

List<Surface> triple(
  String name,
  Fakes Function(Mode mode) fakes,
  List<Object> shows, {
  AppDestination? tab,
  Widget Function()? build,
}) => [
  for (final mode in Mode.values)
    state(
      '${name}_${mode.name}',
      () => fakes(mode),
      shows[mode.index],
      tab: tab,
      build: build,
    ),
];

final states = <Surface>[
  ...triple('dashboard', money, [
    DashboardSkeleton,
    'Atividades recentes',
    'Não foi possível carregar seus dados',
  ], tab: AppDestination.dashboard),
  ...triple('expenses', money, [
    AppSkeletonTile,
    'Nenhum',
    'Falha ao carregar lançamentos',
  ], tab: AppDestination.expenses),
  ...triple(
    'credentials',
    (mode) => Fakes()..credential = (_) => StateCredentials(mode),
    [AppSkeletonTile, 'Nenhuma credencial', 'Falha ao carregar o cofre'],
    tab: AppDestination.credentials,
  ),
  state(
    'vault_loading',
    () => Fakes()..vaultStatus = VaultStatus.loading,
    'Carregando a proteção do cofre',
    tab: AppDestination.credentials,
  ),
  state(
    'vault_unavailable',
    () => Fakes()..vaultStatus = VaultStatus.unavailable,
    'Conclua a proteção do cofre',
    tab: AppDestination.credentials,
  ),
  ...triple('documents', (mode) => Fakes()..document = StateDocuments(mode), [
    AppSkeletonTile,
    'Nenhum documento',
    'Falha ao carregar documentos',
  ], tab: AppDestination.documents),
  ...triple('suppliers', (mode) => Fakes()..supplier = StateSuppliers(mode), [
    AppSkeletonTile,
    'Nenhum fornecedor',
    'Falha ao carregar fornecedores',
  ], tab: AppDestination.suppliers),
  ...triple(
    'categories',
    (mode) => Fakes()
      ..category = StateCategories(mode)
      ..categoriesHang = mode == Mode.loading,
    [AppSkeletonTile, 'Nenhuma categoria', 'Não foi possível carregar'],
    build: () => const CategoriesScreen(),
  ),
  ...triple('goals', (mode) => Fakes()..goals = StateGoals(mode), [
    AppSkeletonTile,
    'Seu próximo objetivo',
    'Não foi possível carregar as metas',
  ], build: goals),
  ...triple('trash', (mode) => Fakes()..trash = StateTrash(mode), [
    AppSkeletonTile,
    'vazia',
    'Não foi possível',
  ], build: () => const TrashScreen()),
  ...triple('search', (mode) => Fakes()..favorites = StateFavorites(mode), [
    AppSkeletonTile,
    'Nenhum favorito',
    'Não foi possível carregar os favoritos',
  ], build: () => const GlobalSearchScreen()),
  ...triple('analysis', money, [
    AnalysisSkeleton,
    AnalysisScreen,
    'Não foi possível carregar a análise',
  ], build: () => const AnalysisScreen()),
  ...triple('recurring', money, [
    AppSkeletonTile,
    'Nenhuma despesa recorrente',
    'Falha ao carregar recorrências',
  ], build: () => const RecurringExpensesScreen()),
];

Future<void> raiseKeyboard(
  WidgetTester tester,
  Config config,
  Surface surface,
  Set<String> errors,
  Future<void> Function() shot,
) async {
  await scrollThrough(tester);
  await settle(tester);
  final field = find.byType(EditableText).last;
  await tester.ensureVisible(field);
  await settle(tester);
  await tester.tap(field.hitTestable());
  await tester.pump();
  applyView(tester, config, keyboard: 300);
  await settle(tester);
  await shot();
  final limit = config.size.height - 300;
  bool visible(Finder finder) {
    final rect = tester.getRect(finder);
    return finder.hitTestable().evaluate().isNotEmpty &&
        rect.top >= 0 &&
        rect.bottom <= limit + .5;
  }

  final caretLine = tester.getRect(field);
  final caretLineHeight = caretLine.height < 72 ? caretLine.height : 72;
  if (caretLine.top < 0 || caretLine.top + caretLineHeight > limit + .5) {
    errors.add(
      'focused field hidden: ${tester.getRect(field)}, keyboard top $limit',
    );
  }
  final action = find.text(surface.action!);
  if (action.evaluate().isEmpty) {
    tester.testTextInput.hide();
    FocusManager.instance.primaryFocus?.unfocus();
    applyView(tester, config);
    await settle(tester);
    if (action.hitTestable().evaluate().isEmpty) {
      errors.add('primary action "${surface.action}" missing without keyboard');
    }
    return;
  }
  await reach(tester, action);
  if (action.evaluate().isEmpty) {
    errors.add('primary action "${surface.action}" not found');
    return;
  }
  if (!visible(action.last)) {
    await tester.ensureVisible(action.last);
    await settle(tester);
  }
  if (!visible(action.last)) {
    errors.add(
      'primary action "${surface.action}" unreachable: '
      '${tester.getRect(action.last)}, keyboard top $limit',
    );
  }
}

Future<Iterable<String>> targets(
  WidgetTester tester, {
  required bool frameworkSized,
}) async {
  final found = <String>[];
  for (final guideline in [
    if (!frameworkSized) androidTapTargetGuideline,
    labeledTapTargetGuideline,
  ]) {
    final result = await guideline.evaluate(tester);
    if (result.passed) continue;
    for (final line in result.reason!.split('\n')) {
      if (!line.startsWith('SemanticsNode')) continue;
      final rect = RegExp(r'Rect\.fromLTRB\([^)]*\)')
          .firstMatch(line)
          ?.group(0);
      final label = RegExp(r'(label|tooltip|value): "([^"]*)').firstMatch(line);
      final size = RegExp(r'but found (Size\([^)]*\))').firstMatch(line);
      found.add(
        size == null
            ? 'unlabeled tap target $rect'
            : 'tap target ${size.group(1)} "${label?.group(2) ?? ''}" $rect',
      );
    }
  }
  return found;
}

void main() {
  setUpAll(() async {
    WidgetController.hitTestWarningShouldBeFatal = true;
    await initVisualTests();
  });

  setUp(mockPlatform);

  final groups = {'A': sheets, 'B': keyboard, 'C': states};
  for (final MapEntry(key: group, value: surfaces) in groups.entries) {
    for (final surface in surfaces) {
      for (final config in [...phone, if (group == 'A') landscape]) {
        final name = '$group-${surface.name}-${configName(config)}';
        testWidgets(name, (tester) async {
          final semantics = tester.ensureSemantics();
          await expectClean(tester, (errors) async {
            final boundary = await pumpApp(
              tester,
              config,
              tab: surface.tab,
              build: surface.build,
              root: surface.root,
              signedOut: surface.signedOut,
              fakes: surface.fakes?.call(),
            );
            var captured = false;
            Future<void> shot() async {
              captured = true;
              await capture(tester, boundary, name);
              errors.addAll(brokenAmounts(tester));
              errors.addAll(
                await targets(
                  tester,
                  frameworkSized:
                      surface.name == 'date_picker' &&
                      (config.size.width < 360 || config == landscape),
                ),
              );
            }

            try {
              for (final step in surface.open) {
                await step(tester);
              }
              final shows = surface.shows;
              if (shows != null && group == 'C') {
                await reach(tester, match(shows));
              }
              if (shows != null && match(shows).evaluate().isEmpty) {
                errors.add('expected $shows is not on screen');
              }
              if (group == 'B') {
                await raiseKeyboard(tester, config, surface, errors, shot);
              } else {
                await shot();
                if (group == 'C' || surface.open.isNotEmpty) {
                  await scrollThrough(tester);
                }
              }
            } catch (error) {
              errors.add(
                'step failed: ${'$error'.split('\n').take(3).join(' ')}',
              );
              if (!captured) await capture(tester, boundary, name);
            }
            await disposeApp(tester);
          });
          semantics.dispose();
        });
      }
    }
  }
}
