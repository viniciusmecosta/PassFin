import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:passfin/app/config/app_theme.dart';
import 'package:passfin/app/navigation/app_destination.dart';
import 'package:passfin/app/view/lock_screen.dart';
import 'package:passfin/app/view/main_screen.dart';
import 'package:passfin/app/viewmodel/navigation_viewmodel.dart';
import 'package:passfin/core/import_export/csv_import_parser.dart';
import 'package:passfin/core/import_export/import_preview_screen.dart';
import 'package:passfin/core/import_export/import_service.dart';
import 'package:passfin/core/import_export/import_validation.dart';
import 'package:passfin/core/security/vault_session.dart';
import 'package:passfin/core/services/drive_connection_service.dart';
import 'package:passfin/features/analysis/view/analysis_screen.dart';
import 'package:passfin/features/auth/repository/auth_repository.dart';
import 'package:passfin/features/auth/view/forgot_password_screen.dart';
import 'package:passfin/features/auth/view/login_screen.dart';
import 'package:passfin/features/auth/view/register_screen.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/category/repository/category_budget_repository.dart';
import 'package:passfin/features/category/view/add_edit_category_screen.dart';
import 'package:passfin/features/category/view/categories_screen.dart';
import 'package:passfin/features/category/viewmodel/category_viewmodel.dart';
import 'package:passfin/features/credentials/view/add_credential_screen.dart';
import 'package:passfin/features/credentials/view/credential_detail_screen.dart';
import 'package:passfin/features/credentials/view/vault_migration_screen.dart';
import 'package:passfin/features/credentials/viewmodel/credential_viewmodel.dart';
import 'package:passfin/features/credentials/widgets/saved_logos_screen.dart';
import 'package:passfin/features/dashboard/repository/dashboard_layout_repository.dart';
import 'package:passfin/features/documents/view/add_document_screen.dart';
import 'package:passfin/features/documents/view/document_detail_screen.dart';
import 'package:passfin/features/documents/view/edit_document_screen.dart';
import 'package:passfin/features/documents/viewmodel/document_viewmodel.dart';
import 'package:passfin/features/expenses/repository/expense_repository.dart';
import 'package:passfin/features/expenses/view/add_edit_recurring_expense_screen.dart';
import 'package:passfin/features/expenses/view/add_expense_screen.dart';
import 'package:passfin/features/expenses/view/expense_detail_screen.dart';
import 'package:passfin/features/expenses/view/export_expenses_screen.dart';
import 'package:passfin/features/expenses/view/recurring_expenses_screen.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';
import 'package:passfin/features/goals/repository/savings_goal_repository.dart';
import 'package:passfin/features/goals/view/savings_goals_screen.dart';
import 'package:passfin/features/search/repository/search_favorites_repository.dart';
import 'package:passfin/features/search/view/global_search_screen.dart';
import 'package:passfin/features/suppliers/view/add_supplier_screen.dart';
import 'package:passfin/features/suppliers/view/supplier_detail_screen.dart';
import 'package:passfin/features/suppliers/viewmodel/supplier_viewmodel.dart';
import 'package:passfin/features/trash/repository/trash_repository.dart';
import 'package:passfin/features/trash/view/trash_screen.dart';
import 'package:passfin/features/user/view/account_center_screen.dart';
import 'package:passfin/features/user/view/backup_restore_screen.dart';
import 'package:passfin/features/user/view/drive_connection_screen.dart';
import 'package:passfin/features/user/view/edit_user_screen.dart';
import 'package:passfin/features/user/view/home_widgets_screen.dart';
import 'package:passfin/features/user/view/navigation_customization_screen.dart';

import '../core/security/memory_vault_store.dart';
import '../helpers/visual_fakes.dart';

typedef Config = ({Size size, double scale, bool dark, bool insets});

const configs = <Config>[
  (size: Size(320, 568), scale: 2.0, dark: false, insets: false),
  (size: Size(360, 640), scale: 1.3, dark: true, insets: false),
  (size: Size(390, 844), scale: 1.0, dark: false, insets: true),
  (size: Size(390, 844), scale: 1.0, dark: true, insets: true),
  (size: Size(844, 390), scale: 1.0, dark: false, insets: false),
];

class Screen {
  const Screen(
    this.name, {
    this.build,
    this.tab,
    this.root = false,
    this.signedOut = false,
    this.legacyVault = false,
    this.query,
  });

  final String name;
  final Widget Function()? build;
  final AppDestination? tab;
  final bool root;
  final bool signedOut;
  final bool legacyVault;
  final String? query;
}

final screens = <Screen>[
  for (final tab in AppDestination.values) Screen('tab_${tab.id}', tab: tab),
  Screen('add_expense', build: () => const AddExpenseScreen()),
  Screen(
    'expense_detail',
    build: () => ExpenseDetailScreen(expense: expenses.first),
  ),
  Screen('recurring_list', build: () => const RecurringExpensesScreen()),
  Screen('recurring_add', build: () => const AddEditRecurringExpenseScreen()),
  Screen(
    'recurring_edit',
    build: () => AddEditRecurringExpenseScreen(expense: recurring.first),
  ),
  Screen('export_expenses', build: () => const ExportExpensesScreen()),
  Screen('categories', build: () => const CategoriesScreen()),
  Screen('category_add', build: () => const AddEditCategoryScreen()),
  Screen(
    'category_edit',
    build: () => AddEditCategoryScreen(category: categories[1]),
  ),
  Screen('analysis', build: () => const AnalysisScreen()),
  Screen('goals', build: () => const SavingsGoalsScreen()),
  Screen(
    'supplier_detail',
    build: () => SupplierDetailScreen(supplier: suppliers.first),
  ),
  Screen('supplier_add', build: () => const AddSupplierScreen()),
  Screen(
    'credential_detail',
    build: () =>
        CredentialDetailScreen(credential: credentialsWith(encrypt).first),
  ),
  Screen('credential_add', build: () => const AddCredentialScreen()),
  Screen('saved_logos', build: () => const SavedLogosScreen()),
  Screen(
    'document_detail',
    build: () => DocumentDetailScreen(document: documents.first),
  ),
  Screen('document_add', build: () => const AddDocumentScreen()),
  Screen(
    'document_edit',
    build: () => EditDocumentScreen(document: documents.first),
  ),
  Screen('trash', build: () => const TrashScreen()),
  Screen('search_empty', build: () => const GlobalSearchScreen()),
  Screen('search_results', build: () => const GlobalSearchScreen(), query: 'a'),
  Screen('edit_user', build: () => const EditUserScreen()),
  Screen('account_center', build: () => const AccountCenterScreen()),
  for (var tab = 0; tab < 3; tab++)
    Screen(
      'backup_restore_$tab',
      build: () => BackupRestoreScreen(initialTab: tab),
    ),
  Screen('navigation', build: () => const NavigationCustomizationScreen()),
  Screen('home_widgets', build: () => const HomeWidgetsScreen()),
  Screen(
    'drive_connection',
    build: () => DriveConnectionScreen(driveService: FakeDrive()),
  ),
  Screen(
    'login',
    build: () => const LoginScreen(),
    root: true,
    signedOut: true,
  ),
  Screen('register', build: () => const RegisterScreen(), signedOut: true),
  Screen(
    'forgot_password',
    build: () => const ForgotPasswordScreen(initialEmail: longMail),
    signedOut: true,
  ),
  Screen(
    'lock',
    build: () => LockScreen(localAuthService: FakeLocalAuth()),
    root: true,
  ),
  Screen('import_preview', build: importPreview),
  Screen(
    'vault_migration',
    build: () => const VaultMigrationScreen(),
    legacyVault: true,
  ),
];

late String Function(String id) encrypt;

Widget importPreview() => ImportPreviewScreen(
  userId: userId,
  importService: FakeImportService(),
  plan: ImportExecutionPlan(
    fileHash: 'hash',
    fileName: 'extrato-consolidado-conta-corrente-empresarial-2026.csv',
    detectedType: CsvImportType.expenses,
    totalLines: 1234,
    totalIncomeMinor: 987654321,
    totalExpenseMinor: 1234567890,
    lineResults: [
      for (var index = 0; index < 6; index++)
        ImportLineValidation<dynamic>(
          lineNumber: 1000 + index,
          rawValues: const {'descricao': longPlace, 'valor': 'abc'},
          parsedItem: index < 4 ? expenses[index] : null,
          errors: index >= 4
              ? const ['O valor informado não é um número válido em reais.']
              : const [],
          warnings: index == 1
              ? const ['Possível duplicidade com um lançamento existente.']
              : const [],
          deduplicationFingerprint: '$index',
          status: index >= 4 ? ImportRowStatus.invalid : ImportRowStatus.valid,
        ),
    ],
  ),
);

void mockChannel(String name, Object? Function(MethodCall) handler) =>
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          MethodChannel(name),
          (call) async => handler(call),
        );

Future<void> loadFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest) {
    final loader = FontLoader(family['family'] as String);
    for (final font in family['fonts'] as List) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
  for (final family in ['Inter', 'Roboto']) {
    await (FontLoader(
      family,
    )..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))).load();
  }
}

Future<void> settle(WidgetTester tester) async {
  for (var frame = 0; frame < 8; frame++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<void> scrollThrough(WidgetTester tester) async {
  for (final state in tester.stateList<ScrollableState>(
    find.byType(Scrollable),
  )) {
    if (!state.mounted) continue;
    final position = state.position;
    if (position.axis != Axis.vertical || !position.hasContentDimensions) {
      continue;
    }
    for (var step = 0; step < 40 && state.mounted; step++) {
      if (position.pixels >= position.maxScrollExtent) break;
      position.jumpTo(
        (position.pixels + position.viewportDimension * 0.8).clamp(
          0,
          position.maxScrollExtent,
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
  final directory = Platform.environment['CAPTURE_DIR'];
  if (Platform.environment['CAPTURE_UI'] != '1' || directory == null) return;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$directory/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

String describe(FlutterErrorDetails details) {
  final location = RegExp(r'(lib/[\w/]+\.dart:\d+)')
      .firstMatch(details.toString())
      ?.group(1);
  final summary = details.exceptionAsString().split('\n').first;
  return '$summary @ ${location ?? 'unknown'}';
}

final _amountPattern = RegExp(r'\d[\d.]*,\d{2}');

Iterable<String> brokenAmounts(WidgetTester tester) sync* {
  for (final paragraph
      in tester.allRenderObjects.whereType<RenderParagraph>()) {
    final text = paragraph.text.toPlainText();
    for (final match in _amountPattern.allMatches(text)) {
      final lines = paragraph
          .getBoxesForSelection(
            TextSelection(baseOffset: match.start, extentOffset: match.end),
          )
          .map((box) => box.top.round())
          .toSet();
      if (lines.length > 1) yield 'amount split across lines: $text';
    }
  }
}

void main() {
  setUpAll(() async {
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    await initializeDateFormatting('pt_BR');
    await loadFonts();
  });

  setUp(() {
    mockChannel('plugins.it_nomads.com/flutter_secure_storage', (_) => null);
    mockChannel(
      'plugins.flutter.io/path_provider',
      (_) => Directory.systemTemp.path,
    );
    mockChannel('home_widget', (_) => true);
  });

  for (final screen in screens) {
    for (final config in configs) {
      final name =
          '${screen.name}-${config.size.width.toInt()}x'
          '${config.size.height.toInt()}-${config.scale}-'
          '${config.dark ? 'dark' : 'light'}';
      testWidgets(name, (tester) async {
        tester.view.physicalSize = config.size;
        tester.view.devicePixelRatio = 1;
        if (config.insets) {
          const insets = FakeViewPadding(top: 47, bottom: 34);
          tester.view.padding = insets;
          tester.view.viewPadding = insets;
        }
        addTearDown(tester.view.reset);

        final store = MemoryVaultStore();
        if (screen.legacyVault) {
          store.documents['users/$userId/credentials/one'] = {
            'location': 'Portal',
            'encrypted_password': 'AAAAAAAAAAAAAAAAAAAAAA==:AAAA',
          };
        }
        final vault = VaultSession(store: store);
        await tester.runAsync(() => vault.open(userId));
        encrypt = screen.legacyVault
            ? (_) => ''
            : (id) => vault.encryption.encryptData('S3nha!2026', recordId: id);

        final auth = AuthViewModel(
          authRepository: FakeAuthRepo(),
          listenToAuthChanges: false,
        )..currentUser = screen.signedOut ? null : user;
        final categoryVM = CategoryViewModel(repository: FakeCategoryRepo());
        final expenseVM = FakeExpenseVM();
        final credentialVM = CredentialViewModel(
          repository: FakeCredentialRepo(credentialsWith(encrypt)),
          encryptionResolver: () => vault.encryption,
        );
        final supplierVM = SupplierViewModel(repository: FakeSupplierRepo());
        final documentVM = DocumentViewModel(
          repository: FakeDocumentRepo(),
          driveService: FakeDrive(),
          clearLocalCache: (_) async {},
        );
        if (!screen.signedOut) {
          await categoryVM.fetchCategories(userId);
          expenseVM.setEnableIncomes(true);
          expenseVM.listenToExpenses(userId);
          credentialVM.listenToCredentials(userId);
          supplierVM.listenToSuppliers(userId);
          documentVM.listenToDocuments(userId);
        }
        final navigation = NavigationViewModel()
          ..updateSuppliersAvailability(true);
        if (screen.tab != null) navigation.navigateTo(screen.tab!);

        final errors = <String>{};
        final previousOnError = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(describe(details));
        final boundary = GlobalKey();
        final navigator = GlobalKey<NavigatorState>();
        try {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                authViewModelProvider.overrideWith((ref) => auth),
                authRepositoryProvider.overrideWithValue(FakeAuthRepo()),
                navigationViewModelProvider.overrideWith((ref) => navigation),
                categoryViewModelProvider.overrideWith((ref) => categoryVM),
                expenseViewModelProvider.overrideWith((ref) => expenseVM),
                credentialViewModelProvider.overrideWith((ref) => credentialVM),
                supplierViewModelProvider.overrideWith((ref) => supplierVM),
                documentViewModelProvider.overrideWith((ref) => documentVM),
                vaultSessionProvider.overrideWith((ref) => vault),
                expenseRepositoryProvider.overrideWithValue(FakeExpenseRepo()),
                categoryBudgetRepositoryProvider.overrideWithValue(
                  FakeBudgetRepo(),
                ),
                savingsGoalRepositoryProvider.overrideWithValue(
                  FakeGoalsRepo(),
                ),
                trashRepositoryProvider.overrideWithValue(FakeTrashRepo()),
                searchFavoritesRepositoryProvider.overrideWithValue(
                  FakeFavoritesRepo(),
                ),
                dashboardLayoutRepositoryProvider.overrideWithValue(
                  FakeLayoutRepo(),
                ),
                driveConnectionServiceProvider.overrideWithValue(
                  FakeConnections(),
                ),
              ],
              child: MaterialApp(
                navigatorKey: navigator,
                debugShowCheckedModeBanner: false,
                theme: AppTheme.getTheme(isDark: config.dark),
                locale: const Locale('pt', 'BR'),
                supportedLocales: const [Locale('pt', 'BR')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                builder: (context, child) => RepaintBoundary(
                  key: boundary,
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.linear(config.scale),
                      disableAnimations: true,
                    ),
                    child: child!,
                  ),
                ),
                home: screen.tab != null
                    ? const MainScreen()
                    : screen.root
                    ? screen.build!()
                    : const SizedBox.shrink(),
              ),
            ),
          );
          if (screen.tab == null && !screen.root) {
            navigator.currentState!.push(
              MaterialPageRoute<void>(builder: (_) => screen.build!()),
            );
          }
          await settle(tester);
          if (screen.query != null) {
            await tester.enterText(
              find.byType(EditableText).first,
              screen.query!,
            );
            await settle(tester);
          }
          await capture(tester, boundary, name);
          errors.addAll(brokenAmounts(tester));
          await scrollThrough(tester);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 30));
        } finally {
          FlutterError.onError = previousOnError;
        }
        final pending = tester.takeException();
        if (pending != null) errors.add('$pending'.split('\n').first);
        expect(errors, isEmpty, reason: errors.join('\n'));
      });
    }
  }
}
