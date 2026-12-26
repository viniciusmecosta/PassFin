import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passfin/core/import_export/import_service.dart';
import 'package:passfin/core/models/credential_model.dart';
import 'package:passfin/core/models/document_model.dart';
import 'package:passfin/core/models/expense_category_model.dart';
import 'package:passfin/core/models/expense_model.dart';
import 'package:passfin/core/models/folder_model.dart';
import 'package:passfin/core/models/recurring_expense_model.dart';
import 'package:passfin/core/models/supplier_model.dart';
import 'package:passfin/core/models/user_model.dart';
import 'package:passfin/core/services/drive_connection_service.dart';
import 'package:passfin/core/services/drive_service.dart';
import 'package:passfin/core/services/local_auth_service.dart';
import 'package:passfin/features/auth/repository/auth_repository.dart';
import 'package:passfin/features/category/repository/category_budget_repository.dart';
import 'package:passfin/features/category/repository/category_repository.dart';
import 'package:passfin/features/credentials/repository/credential_repository.dart';
import 'package:passfin/features/dashboard/repository/dashboard_layout_repository.dart';
import 'package:passfin/features/documents/repository/document_repository.dart';
import 'package:passfin/features/expenses/repository/expense_repository.dart';
import 'package:passfin/features/expenses/repository/recurring_expense_repository.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';
import 'package:passfin/features/goals/model/savings_goal.dart';
import 'package:passfin/features/goals/repository/savings_goal_repository.dart';
import 'package:passfin/features/search/repository/search_favorites_repository.dart';
import 'package:passfin/features/suppliers/repository/supplier_repository.dart';
import 'package:passfin/features/trash/repository/trash_repository.dart';

const userId = 'user';
const longName =
    'Maria Fernanda de Albuquerque Vasconcelos Cavalcanti Montenegro';
const longPlace =
    'Supermercado Atacadista Internacional Boa Esperança do Vale Ltda';
const longMail =
    'maria.fernanda.albuquerque.vasconcelos@empresa-exemplo.com.br';

final now = DateTime.now();
DateTime daysAgo(int days) =>
    DateTime(now.year, now.month, (now.day - days).clamp(1, 28));

final user = User(
  id: userId,
  name: longName,
  email: longMail,
  phoneNumber: '(11) 98765-4321',
  enableIncomes: true,
  enableSuppliers: true,
);

final categories = [
  for (final (index, name) in [
    'Alimentação e supermercado do mês',
    'Moradia, condomínio e manutenção residencial',
    'Transporte',
    'Saúde e bem-estar da família',
    'Educação continuada',
    'Lazer',
  ].indexed)
    ExpenseCategory(
      id: 'cat$index',
      name: name,
      iconCodePoint: Icons.shopping_cart.codePoint,
      colorValue: Colors.primaries[index * 2].toARGB32(),
    ),
];

final expenses = [
  for (var index = 0; index < 12; index++)
    Expense(
      id: 'exp$index',
      amount: index == 0 ? 1234567.89 : 98765.43 / (index + 1),
      date: daysAgo(index),
      categoryId: 'cat${index % categories.length}',
      location: index.isEven ? longPlace : 'Padaria',
      motivation: 'Compra mensal de mantimentos e produtos de limpeza',
      isIncome: index % 5 == 1,
      currentInstallment: index == 0 ? 11 : null,
      totalInstallments: index == 0 ? 48 : null,
      installmentGroupId: index == 0 ? 'group' : null,
    ),
];

final recurring = [
  for (var index = 0; index < 4; index++)
    RecurringExpense(
      id: 'rec$index',
      amount: 987654.32 / (index + 1),
      categoryId: 'cat$index',
      location: longPlace,
      motivation: 'Assinatura anual do plano empresarial completo',
      frequency: RecurrenceFrequency.values[index % 3],
      startDate: daysAgo(20),
      dayOfMonth: 10,
      dayOfWeek: 2,
    ),
];

final suppliers = [
  for (var index = 0; index < 6; index++)
    Supplier(
      id: 'sup$index',
      name: index.isEven
          ? 'Distribuidora Nacional de Materiais de Construção $index S.A.'
          : 'Gráfica $index',
      representativeName: longName,
      email: longMail,
      phoneNumber: '(11) 98765-4321',
      notes: 'Entrega apenas em dias úteis, mediante agendamento prévio. ' * 3,
    ),
];

final folders = [
  Folder(
    id: 'folder',
    name: 'Contas corporativas e serviços financeiros',
    createdAt: daysAgo(90),
  ),
];

List<Credential> credentialsWith(String Function(String id) encrypt) => [
  for (var index = 0; index < 6; index++)
    Credential(
      id: 'cred$index',
      location: index.isEven
          ? 'Portal do Banco Cooperativo Internacional $index'
          : 'Email $index',
      login: longMail,
      encryptedPassword: encrypt('cred$index'),
      email: longMail,
      phoneNumber: '(11) 98765-4321',
      notes: 'Pergunta de segurança cadastrada no atendimento presencial. ' * 3,
    ),
];

final documents = [
  for (var index = 0; index < 5; index++)
    Document(
      id: 'doc$index',
      documentName:
          'Carteira Nacional de Habilitação Internacional de $longName',
      number: '123.456.789-00 / RG 12.345.678-9 SSP',
      issueDate: daysAgo(400),
      expiryDate: now.add(Duration(days: index * 20 - 10)),
      additionalFields: const {
        'Órgão emissor responsável': 'Departamento Estadual de Trânsito',
        'Categoria': 'AB com observação de atividade remunerada',
      },
      attachments: [
        Attachment(
          name: 'digitalizacao-frente-e-verso-documento-original-2026.pdf',
          type: 'pdf',
          driveId: 'drive$index',
        ),
      ],
    ),
];

final trash = [
  for (var index = 0; index < 5; index++)
    TrashEntry(
      id: 'trash$index',
      collection: TrashRepository.supportedCollections.elementAt(index % 4),
      title: '$longPlace $index',
      deletedAt: now.subtract(Duration(days: index * 6)),
      records: const [],
    ),
];

class FakeAuthRepo extends Fake implements AuthRepository {
  @override
  getCurrentFirebaseUser() => null;
}

class FakeExpenseRepo extends Fake implements ExpenseRepository {
  @override
  Stream<ExpenseStreamSnapshot> getExpensesWithMetadataStream(String userId) =>
      Stream.value(
        ExpenseStreamSnapshot(
          expenses: expenses,
          isFromCache: false,
          hasPendingWrites: false,
        ),
      );

  @override
  Stream<ExpenseStreamSnapshot> watchPeriod(
    String userId,
    DateTime start,
    DateTime end,
  ) => getExpensesWithMetadataStream(userId);

  @override
  Future<List<Expense>> getExpensesForInstallmentGroup(
    String userId,
    String groupId,
  ) async => [expenses.first];
}

class FakeRecurringRepo extends Fake implements RecurringExpenseRepository {
  @override
  Stream<List<RecurringExpense>> getRecurringExpensesStream(String userId) =>
      Stream.value(recurring);
}

class FakeExpenseVM extends ExpenseViewModel {
  FakeExpenseVM({
    ExpenseRepository? repository,
    RecurringExpenseRepository? recurringRepository,
  }) : super(
         repository: repository ?? FakeExpenseRepo(),
         recurringRepository: recurringRepository ?? FakeRecurringRepo(),
         widgetSnapshotWriter: (_) async {},
       );

  @override
  Future<void> checkAndCreateRecurringInstances(String userId) async {}
}

class FakeCategoryRepo extends Fake implements CategoryRepository {
  @override
  Future<List<ExpenseCategory>> getCategoriesForUser(String userId) async => [
    ...categories,
  ];
}

class FakeBudgetRepo extends Fake implements CategoryBudgetRepository {
  static const budgets = {'cat0': 150000000, 'cat1': 500000, 'cat2': 90000};

  @override
  Stream<Map<String, int>> watchBudgets(String userId) => Stream.value(budgets);

  @override
  Stream<Map<String, int>> watchBudgetsForMonth(
    String userId,
    DateTime month,
  ) => Stream.value(budgets);
}

class FakeCredentialRepo extends Fake implements CredentialRepository {
  FakeCredentialRepo(this.credentials);

  final List<Credential> credentials;

  @override
  Stream<List<Credential>> getCredentialsStreamForUser(String userId) =>
      Stream.value(credentials);

  @override
  Stream<List<Folder>> getFoldersStreamForUser(String userId) =>
      Stream.value(folders);
}

class FakeSupplierRepo extends Fake implements SupplierRepository {
  @override
  Stream<List<Supplier>> getSuppliersStreamForUser(String userId) =>
      Stream.value([...suppliers]);
}

class FakeDocumentRepo extends Fake implements DocumentRepository {
  @override
  Stream<List<Document>> getDocumentsStream(String userId) =>
      Stream.value(documents);

  @override
  Future<List<String>> getPendingAttachmentCleanup(String userId) async => [];
}

class FakeTrashRepo extends Fake implements TrashRepository {
  @override
  Stream<List<TrashEntry>> watch(String userId) => Stream.value(trash);

  @override
  Future<int> purgeExpired(String userId, {DateTime? now}) async => 0;
}

class FakeGoalsRepo extends Fake implements SavingsGoalRepository {
  @override
  Future<void> resumePendingDeletions(String userId) async {}

  @override
  Stream<List<SavingsGoal>> watchGoals(String userId) => Stream.value([
    for (var index = 0; index < 3; index++)
      SavingsGoal(
        id: 'goal$index',
        name: 'Reserva para a viagem internacional da família $index',
        targetMinor: 123456789,
        savedMinor: 45678901 * index,
        createdAt: daysAgo(60),
      ),
  ]);

  @override
  Stream<List<GoalMovement>> watchMovements(String userId, String goalId) =>
      Stream.value(const []);
}

class FakeFavoritesRepo extends Fake implements SearchFavoritesRepository {
  @override
  Stream<Set<String>> watch(String userId) => Stream.value(const {});
}

class FakeLayoutRepo extends Fake implements DashboardLayoutRepository {
  @override
  Stream<DashboardLayout> watch(String userId) =>
      Stream.value(const DashboardLayout());
}

class FakeDrive extends DriveService {
  @override
  Future<bool> ensureAuthorized({bool allowInteractive = true}) async => true;
}

class FakeConnections extends DriveConnectionService {
  @override
  Future<DriveConnection?> readConnection(String userId) async =>
      const DriveConnection(accountId: 'google', email: longMail);
}

class FakeLocalAuth extends Fake implements LocalAuthService {
  @override
  Future<LocalAuthAvailability> checkAvailability() async =>
      LocalAuthAvailability.values.first;

  @override
  Future<LocalAuthResult> authenticateLocal({String reason = ''}) async =>
      LocalAuthResult.cancelled;
}

class FakeImportService extends Fake implements ImportService {}
