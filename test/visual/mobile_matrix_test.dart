import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passfin/app/navigation/app_destination.dart';
import 'package:passfin/app/view/lock_screen.dart';
import 'package:passfin/core/import_export/csv_import_parser.dart';
import 'package:passfin/core/import_export/import_preview_screen.dart';
import 'package:passfin/core/import_export/import_service.dart';
import 'package:passfin/core/import_export/import_validation.dart';
import 'package:passfin/features/analysis/view/analysis_screen.dart';
import 'package:passfin/features/auth/view/forgot_password_screen.dart';
import 'package:passfin/features/auth/view/login_screen.dart';
import 'package:passfin/features/auth/view/register_screen.dart';
import 'package:passfin/features/category/view/add_edit_category_screen.dart';
import 'package:passfin/features/category/view/categories_screen.dart';
import 'package:passfin/features/credentials/view/add_credential_screen.dart';
import 'package:passfin/features/credentials/view/credential_detail_screen.dart';
import 'package:passfin/features/credentials/view/vault_migration_screen.dart';
import 'package:passfin/features/credentials/widgets/saved_logos_screen.dart';
import 'package:passfin/features/documents/view/add_document_screen.dart';
import 'package:passfin/features/documents/view/document_detail_screen.dart';
import 'package:passfin/features/documents/view/edit_document_screen.dart';
import 'package:passfin/features/expenses/view/add_edit_recurring_expense_screen.dart';
import 'package:passfin/features/expenses/view/add_expense_screen.dart';
import 'package:passfin/features/expenses/view/expense_detail_screen.dart';
import 'package:passfin/features/expenses/view/export_expenses_screen.dart';
import 'package:passfin/features/expenses/view/recurring_expenses_screen.dart';
import 'package:passfin/features/goals/view/savings_goals_screen.dart';
import 'package:passfin/features/search/view/global_search_screen.dart';
import 'package:passfin/features/suppliers/view/add_supplier_screen.dart';
import 'package:passfin/features/suppliers/view/supplier_detail_screen.dart';
import 'package:passfin/features/trash/view/trash_screen.dart';
import 'package:passfin/features/user/view/account_center_screen.dart';
import 'package:passfin/features/user/view/backup_restore_screen.dart';
import 'package:passfin/features/user/view/drive_connection_screen.dart';
import 'package:passfin/features/user/view/edit_user_screen.dart';
import 'package:passfin/features/user/view/home_widgets_screen.dart';
import 'package:passfin/features/user/view/navigation_customization_screen.dart';

import '../helpers/visual_fakes.dart';
import '../helpers/visual_harness.dart';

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
    this.incomes = true,
    this.query,
  });

  final String name;
  final Widget Function()? build;
  final AppDestination? tab;
  final bool root;
  final bool signedOut;
  final bool legacyVault;
  final bool incomes;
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
  for (final tab in [
    AppDestination.dashboard,
    AppDestination.expenses,
    AppDestination.profile,
  ])
    Screen('sem_receitas_tab_${tab.id}', tab: tab, incomes: false),
  Screen(
    'sem_receitas_add_expense',
    build: () => const AddExpenseScreen(),
    incomes: false,
  ),
  Screen(
    'sem_receitas_expense_detail',
    build: () => ExpenseDetailScreen(expense: expenses.first),
    incomes: false,
  ),
  Screen(
    'sem_receitas_analysis',
    build: () => const AnalysisScreen(),
    incomes: false,
  ),
  Screen(
    'vault_migration',
    build: () => const VaultMigrationScreen(),
    legacyVault: true,
  ),
];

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

void main() {
  setUpAll(initVisualTests);

  setUp(mockPlatform);

  for (final screen in screens) {
    for (final config in configs) {
      final name = '${screen.name}-${configName(config)}';
      testWidgets(name, (tester) async {
        await expectClean(tester, (errors) async {
          final boundary = await pumpApp(
            tester,
            config,
            tab: screen.tab,
            build: screen.build,
            root: screen.root,
            signedOut: screen.signedOut,
            legacyVault: screen.legacyVault,
            incomes: screen.incomes,
          );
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
          await disposeApp(tester);
        });
      });
    }
  }
}
