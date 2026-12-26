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
import 'package:passfin/core/models/credential_model.dart';
import 'package:passfin/app/config/app_theme.dart';
import 'package:passfin/app/navigation/app_destination.dart';
import 'package:passfin/app/view/main_screen.dart';
import 'package:passfin/app/viewmodel/navigation_viewmodel.dart';
import 'package:passfin/core/security/vault_session.dart';
import 'package:passfin/core/services/drive_connection_service.dart';
import 'package:passfin/features/auth/repository/auth_repository.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/category/repository/category_budget_repository.dart';
import 'package:passfin/features/category/repository/category_repository.dart';
import 'package:passfin/features/category/viewmodel/category_viewmodel.dart';
import 'package:passfin/features/credentials/repository/credential_repository.dart';
import 'package:passfin/features/credentials/viewmodel/credential_viewmodel.dart';
import 'package:passfin/features/dashboard/repository/dashboard_layout_repository.dart';
import 'package:passfin/features/documents/repository/document_repository.dart';
import 'package:passfin/features/documents/viewmodel/document_viewmodel.dart';
import 'package:passfin/features/expenses/repository/expense_repository.dart';
import 'package:passfin/features/expenses/repository/recurring_expense_repository.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';
import 'package:passfin/features/goals/repository/savings_goal_repository.dart';
import 'package:passfin/features/search/repository/search_favorites_repository.dart';
import 'package:passfin/features/suppliers/repository/supplier_repository.dart';
import 'package:passfin/features/suppliers/viewmodel/supplier_viewmodel.dart';
import 'package:passfin/features/trash/repository/trash_repository.dart';

import '../core/security/memory_vault_store.dart';
import 'visual_fakes.dart';

typedef Config = ({Size size, double scale, bool dark, bool insets});

late String Function(String id) encrypt;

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

String configName(Config config) =>
    '${config.size.width.toInt()}x${config.size.height.toInt()}-'
    '${config.scale}-${config.dark ? 'dark' : 'light'}';

Future<void> initVisualTests() async {
  setupFirebaseCoreMocks();
  await Firebase.initializeApp();
  await initializeDateFormatting('pt_BR');
  await loadFonts();
}

void mockPlatform() {
  mockChannel('plugins.it_nomads.com/flutter_secure_storage', (_) => null);
  mockChannel(
    'plugins.flutter.io/path_provider',
    (_) => Directory.systemTemp.path,
  );
  mockChannel('home_widget', (_) => true);
}

class Fakes {
  ExpenseRepository expense = FakeExpenseRepo();
  RecurringExpenseRepository recurring = FakeRecurringRepo();
  CategoryRepository category = FakeCategoryRepo();
  CategoryBudgetRepository budget = FakeBudgetRepo();
  CredentialRepository Function(List<Credential>) credential =
      FakeCredentialRepo.new;
  SupplierRepository supplier = FakeSupplierRepo();
  DocumentRepository document = FakeDocumentRepo();
  TrashRepository trash = FakeTrashRepo();
  SavingsGoalRepository goals = FakeGoalsRepo();
  SearchFavoritesRepository favorites = FakeFavoritesRepo();
  bool categoriesHang = false;
  VaultStatus? vaultStatus;
}

void applyView(WidgetTester tester, Config config, {double keyboard = 0}) {
  tester.view.physicalSize = config.size;
  tester.view.devicePixelRatio = 1;
  if (config.insets) {
    tester.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
    tester.view.padding = FakeViewPadding(
      top: 47,
      bottom: keyboard > 0 ? 0 : 34,
    );
  }
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
}

Future<GlobalKey> pumpApp(
  WidgetTester tester,
  Config config, {
  AppDestination? tab,
  Widget Function()? build,
  bool root = false,
  bool signedOut = false,
  bool legacyVault = false,
  bool incomes = true,
  Fakes? fakes,
}) async {
  final repos = fakes ?? Fakes();
  applyView(tester, config);
  addTearDown(tester.view.reset);

  final store = MemoryVaultStore();
  if (legacyVault) {
    store.documents['users/$userId/credentials/one'] = {
      'location': 'Portal',
      'encrypted_password': 'AAAAAAAAAAAAAAAAAAAAAA==:AAAA',
    };
  }
  final vault = VaultSession(store: store);
  await tester.runAsync(() => vault.open(userId));
  encrypt = legacyVault
      ? (_) => ''
      : (id) => vault.encryption.encryptData('S3nha!2026', recordId: id);

  final auth = AuthViewModel(
    authRepository: FakeAuthRepo(),
    listenToAuthChanges: false,
  )..currentUser = signedOut ? null : user.copyWith(enableIncomes: incomes);
  final categoryVM = CategoryViewModel(repository: repos.category);
  final expenseVM = FakeExpenseVM(
    repository: repos.expense,
    recurringRepository: repos.recurring,
  );
  final credentialVM = CredentialViewModel(
    repository: repos.credential(credentialsWith(encrypt)),
    encryptionResolver: () => vault.encryption,
  );
  final supplierVM = SupplierViewModel(repository: repos.supplier);
  final documentVM = DocumentViewModel(
    repository: repos.document,
    driveService: FakeDrive(),
    clearLocalCache: (_) async {},
  );
  if (!signedOut) {
    final categoriesFetch = categoryVM.fetchCategories(userId);
    if (!repos.categoriesHang) await categoriesFetch;
    expenseVM.setEnableIncomes(true);
    expenseVM.listenToExpenses(userId);
    credentialVM.listenToCredentials(userId);
    supplierVM.listenToSuppliers(userId);
    documentVM.listenToDocuments(userId);
  }
  if (repos.vaultStatus != null) vault.status = repos.vaultStatus!;
  final navigation = NavigationViewModel()..updateSuppliersAvailability(true);
  if (tab != null) navigation.navigateTo(tab);

  final boundary = GlobalKey();
  final navigator = GlobalKey<NavigatorState>();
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
        expenseRepositoryProvider.overrideWithValue(repos.expense),
        categoryBudgetRepositoryProvider.overrideWithValue(repos.budget),
        savingsGoalRepositoryProvider.overrideWithValue(repos.goals),
        trashRepositoryProvider.overrideWithValue(repos.trash),
        searchFavoritesRepositoryProvider.overrideWithValue(repos.favorites),
        dashboardLayoutRepositoryProvider.overrideWithValue(FakeLayoutRepo()),
        driveConnectionServiceProvider.overrideWithValue(FakeConnections()),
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
        home: tab != null
            ? const MainScreen()
            : root
            ? build!()
            : const SizedBox.shrink(),
      ),
    ),
  );
  if (tab == null && !root) {
    navigator.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => build!()),
    );
  }
  await settle(tester);
  return boundary;
}

Future<void> disposeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 30));
}

Future<void> expectClean(
  WidgetTester tester,
  Future<void> Function(Set<String> errors) body,
) async {
  final errors = <String>{};
  final previousOnError = FlutterError.onError;
  FlutterError.onError = (details) => errors.add(describe(details));
  try {
    await body(errors);
  } finally {
    FlutterError.onError = previousOnError;
  }
  final pending = tester.takeException();
  if (pending != null) errors.add('$pending'.split('\n').first);
  expect(errors, isEmpty, reason: errors.join('\n'));
}
