import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:passfin/core/models/expense_model.dart';
import 'package:passfin/core/search/search_normalizer.dart';
import 'package:passfin/core/models/recurring_expense_model.dart';
import 'package:passfin/core/services/csv_service.dart';
import 'package:passfin/core/services/home_widget_service.dart';
import 'package:passfin/core/services/home_widget_snapshot.dart';
import 'package:passfin/core/services/data_import_service.dart';
import 'package:passfin/core/services/pdf_service.dart';
import 'package:passfin/features/analysis/viewmodel/analysis_viewmodel.dart';
import 'package:passfin/features/category/viewmodel/category_viewmodel.dart';
import 'package:passfin/core/money/money.dart';
import 'package:passfin/core/operations/operation_result.dart';
import 'package:passfin/core/time/app_clock.dart';
import 'package:passfin/features/credentials/repository/credential_repository.dart';
import 'package:passfin/features/expenses/domain/installment_calculator.dart';
import 'package:passfin/core/import_export/import_service.dart';
import 'package:passfin/features/expenses/application/expense_transfer_service.dart';
import 'package:passfin/features/expenses/application/recurrence_generation_coordinator.dart';
import 'package:passfin/features/expenses/application/recurrence_deletion_service.dart';
import 'package:passfin/features/expenses/application/recurrence_committer.dart';
import 'package:passfin/features/expenses/application/recurrence_service.dart';
import 'package:passfin/features/expenses/domain/recurrence_occurrence.dart';
import 'package:passfin/features/expenses/repository/expense_repository.dart';
import 'package:passfin/features/trash/repository/trash_repository.dart';
import 'package:passfin/features/expenses/repository/recurrence_occurrence_repository.dart';
import 'package:passfin/features/expenses/repository/recurring_expense_repository.dart';

enum ExpenseSyncStatus { loading, cached, pending, synced, failed }

class ExpenseViewModel extends ChangeNotifier {
  final ExpenseRepository _repository;
  final RecurringExpenseRepository _recurringRepository;
  final RecurrenceOccurrenceRepository _occurrenceRepository;
  final RecurrenceService _recurrenceService;
  final RecurrenceDeletionService _recurrenceDeletionService;
  final ImportService _importService;
  final CsvService _csvService;
  final PdfService _pdfService;
  final DataImportService _dataImportService;
  final AppClock _clock;
  final TrashRepository _trashRepository;
  final Future<void> Function(HomeWidgetSnapshot) _widgetSnapshotWriter;
  bool _hasWidgetData = false;
  bool _disposed = false;
  late final ExpenseTransferService _transferService;
  late final RecurrenceGenerationCoordinator _generationCoordinator;

  ExpenseViewModel({
    ExpenseRepository? repository,
    RecurringExpenseRepository? recurringRepository,
    RecurrenceOccurrenceRepository? occurrenceRepository,
    RecurrenceService? recurrenceService,
    RecurrenceDeletionService? recurrenceDeletionService,
    ImportService? importService,
    CsvService? csvService,
    PdfService? pdfService,
    DataImportService? dataImportService,
    AppClock? clock,
    TrashRepository? trashRepository,
    Future<void> Function(HomeWidgetSnapshot)? widgetSnapshotWriter,
  }) : _widgetSnapshotWriter =
           widgetSnapshotWriter ?? HomeWidgetService.updateSnapshot,
       _repository = repository ?? ExpenseRepository(),
       _recurringRepository =
           recurringRepository ?? RecurringExpenseRepository(),
       _occurrenceRepository =
           occurrenceRepository ?? RecurrenceOccurrenceRepository(),
       _recurrenceService =
           recurrenceService ??
           RecurrenceService(
             expenseRepository: repository ?? ExpenseRepository(),
             recurringRepository:
                 recurringRepository ?? RecurringExpenseRepository(),
             occurrenceRepository:
                 occurrenceRepository ?? RecurrenceOccurrenceRepository(),
             clock: clock ?? const SystemAppClock(),
           ),
       _recurrenceDeletionService =
           recurrenceDeletionService ??
           RecurrenceDeletionService(
             recurringRepository:
                 recurringRepository ?? RecurringExpenseRepository(),
             expenseRepository: repository ?? ExpenseRepository(),
             occurrenceRepository:
                 occurrenceRepository ?? RecurrenceOccurrenceRepository(),
             clock: clock ?? const SystemAppClock(),
           ),
       _importService =
           importService ??
           ImportService(
             expenseRepository: repository ?? ExpenseRepository(),
             credentialRepository: CredentialRepository(),
             recurringRepository:
                 recurringRepository ?? RecurringExpenseRepository(),
           ),
       _csvService = csvService ?? CsvService(),
       _pdfService = pdfService ?? PdfService(),
       _dataImportService = dataImportService ?? DataImportService(),
       _clock = clock ?? const SystemAppClock(),
       _trashRepository = trashRepository ?? TrashRepository() {
    _transferService = ExpenseTransferService(
      importService: _importService,
      csvService: _csvService,
      pdfService: _pdfService,
      dataImportService: _dataImportService,
      expenseRepository: _repository,
    );
    _generationCoordinator = RecurrenceGenerationCoordinator(
      recurrenceService: _recurrenceService,
    );
    final now = _clock.now();
    _selectedMonth = DateTime(now.year, now.month);
  }

  List<Expense> _allExpenses = [];
  List<Expense> _currentDisplayItems = [];
  List<RecurringExpense> _recurringExpenses = [];
  bool _isLoading = true;
  bool _isExportingCsv = false;
  bool _isExportingPdf = false;
  bool _isImportingCsv = false;
  List<String> _selectedCategoryIds = [];
  bool? _filterIsIncome;
  late DateTime _selectedMonth;
  String _searchQuery = '';
  bool _searchAllPeriods = false;
  StreamSubscription? _expensesSubscription;
  StreamSubscription? _recurringExpensesSubscription;
  bool _isListening = false;
  String? _activeUserId;
  String? _loadErrorMessage;
  ExpenseSyncStatus _syncStatus = ExpenseSyncStatus.loading;
  DateTime? _lastServerConfirmation;
  bool _enableIncomes = false;

  @Deprecated('UI animation state belongs to presentation layer')
  void setListKey(GlobalKey<SliverAnimatedListState>? key) {}

  String? get activeUserId => _activeUserId;
  bool get enableIncomes => _enableIncomes;

  List<Expense> get allExpenses => _allExpenses;

  @visibleForTesting
  set allExpenses(List<Expense> expenses) {
    _allExpenses = expenses;
    notifyListeners();
  }

  List<Expense> get currentDisplayItems => _currentDisplayItems;

  List<RecurringExpense> get recurringExpenses => _recurringExpenses;

  bool get isLoading => _isLoading;
  String? get loadErrorMessage => _loadErrorMessage;
  ExpenseSyncStatus get syncStatus => _syncStatus;
  DateTime? get lastServerConfirmation => _lastServerConfirmation;

  bool get isExportingCsv => _isExportingCsv;

  bool get isExportingPdf => _isExportingPdf;

  bool get isImportingCsv => _isImportingCsv;

  ImportService get importService => _importService;

  List<String> get selectedCategoryIds => _selectedCategoryIds;

  bool? get filterIsIncome => _filterIsIncome;

  DateTime get selectedMonth => _selectedMonth;

  String get searchQuery => _searchQuery;

  bool get searchAllPeriods => _searchAllPeriods;

  bool get hasActiveFilters =>
      _selectedCategoryIds.isNotEmpty ||
      _filterIsIncome != null ||
      _searchQuery.isNotEmpty;

  List<Expense> get filteredExpenses {
    List<Expense> filtered = List.from(_allExpenses);
    if (_filterIsIncome != null) {
      filtered = filtered
          .where((exp) => (exp.isIncome ?? false) == _filterIsIncome)
          .toList();
    }
    if (_selectedCategoryIds.isNotEmpty) {
      filtered = filtered
          .where(
            (exp) =>
                exp.categoryId != null &&
                _selectedCategoryIds.contains(exp.categoryId),
          )
          .toList();
    }
    return filtered;
  }

  List<Expense> get monthlyFilteredExpenses {
    return filteredExpenses
        .where(
          (exp) =>
              exp.date.year == _selectedMonth.year &&
              exp.date.month == _selectedMonth.month,
        )
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  double get currentMonthTotal {
    List<Expense> baseList = _searchAllPeriods
        ? filteredExpenses
        : monthlyFilteredExpenses;
    if (_searchQuery.isNotEmpty) {
      baseList = baseList.where((exp) {
        final loc = exp.location != null ? _sanitize(exp.location!) : '';
        final mot = exp.motivation != null ? _sanitize(exp.motivation!) : '';
        return loc.contains(_searchQuery) || mot.contains(_searchQuery);
      }).toList();
    }
    final totalMinor = baseList
        .where((e) => e.isIncome != true)
        .fold<int>(0, (sum, exp) => sum + exp.money.amountMinor);
    return Money.fromCents(totalMinor).toDouble();
  }

  double get currentMonthIncomeTotal {
    List<Expense> baseList = _searchAllPeriods
        ? filteredExpenses
        : monthlyFilteredExpenses;
    if (_searchQuery.isNotEmpty) {
      baseList = baseList.where((exp) {
        final loc = exp.location != null ? _sanitize(exp.location!) : '';
        final mot = exp.motivation != null ? _sanitize(exp.motivation!) : '';
        return loc.contains(_searchQuery) || mot.contains(_searchQuery);
      }).toList();
    }
    final totalMinor = baseList
        .where((e) => e.isIncome == true)
        .fold<int>(0, (sum, exp) => sum + exp.money.amountMinor);
    return Money.fromCents(totalMinor).toDouble();
  }

  double get currentMonthBalance {
    return currentMonthIncomeTotal - currentMonthTotal;
  }

  String _sanitize(String input) {
    return SearchNormalizer.normalize(input);
  }

  void setSearchQuery(String query) {
    _searchQuery = _sanitize(query);
    _updateDisplayList(animate: true);
  }

  void setSearchAllPeriods(bool value) {
    if (_searchAllPeriods != value) {
      _searchAllPeriods = value;
      _updateDisplayList(animate: false);
    }
  }

  void setSelectedMonth(DateTime month) {
    _selectedMonth = month;
    _updateDisplayList(animate: false);
  }

  void setCategoryFilter(List<String> categoryIds) {
    _selectedCategoryIds = categoryIds;
    _updateDisplayList(animate: true);
  }

  void setTypeFilter(bool? isIncome) {
    _filterIsIncome = isIncome;
    _updateDisplayList(animate: true);
  }

  void setFilters({List<String>? categories, bool? type}) {
    if (categories != null) {
      _selectedCategoryIds = List.from(categories);
    }
    _filterIsIncome = type;
    _updateDisplayList(animate: true);
  }

  void clearFilters() {
    _selectedCategoryIds = [];
    _filterIsIncome = null;
    _updateDisplayList(animate: true);
  }

  void setEnableIncomes(bool value) {
    if (_enableIncomes != value) {
      _enableIncomes = value;
      _syncHomeWidgets();

      Future.microtask(() {
        if (!_disposed) _updateDisplayList(animate: false);
      });
    }
  }

  void _syncHomeWidgets() {
    final uid = _activeUserId;
    if (uid == null || !_hasWidgetData) return;
    unawaited(
      _widgetSnapshotWriter(
        HomeWidgetSnapshot.fromExpenses(
          userId: uid,
          expenses: _allExpenses,
          now: _clock.now(),
          showIncome: _enableIncomes,
        ),
      ),
    );
  }

  void _setLoading(bool value) {
    if (_isLoading != value) {
      _isLoading = value;
      notifyListeners();
    }
  }

  void _setExportingCsv(bool value) {
    if (_isExportingCsv != value) {
      _isExportingCsv = value;
      notifyListeners();
    }
  }

  void _setExportingPdf(bool value) {
    if (_isExportingPdf != value) {
      _isExportingPdf = value;
      notifyListeners();
    }
  }

  void _setImportingCsv(bool value) {
    if (_isImportingCsv != value) {
      _isImportingCsv = value;
      notifyListeners();
    }
  }

  void listenToExpenses(String userId) {
    if (_isListening && _activeUserId == userId) return;
    if (_activeUserId != null && _activeUserId != userId) {
      _allExpenses = [];
      _currentDisplayItems = [];
      _recurringExpenses = [];
      _lastServerConfirmation = null;
      notifyListeners();
    }
    if (_activeUserId != userId) _hasWidgetData = false;
    _activeUserId = userId;
    if (!_isLoading) _setLoading(true);
    _loadErrorMessage = null;
    _syncStatus = ExpenseSyncStatus.loading;

    _expensesSubscription?.cancel();
    _expensesSubscription = _repository
        .getExpensesWithMetadataStream(userId)
        .listen(
          (snapshot) {
            if (_activeUserId != userId) return;
            _allExpenses = snapshot.expenses;
            _syncStatus = snapshot.hasPendingWrites
                ? ExpenseSyncStatus.pending
                : snapshot.isFromCache
                ? ExpenseSyncStatus.cached
                : ExpenseSyncStatus.synced;
            if (_syncStatus == ExpenseSyncStatus.synced) {
              _lastServerConfirmation = _clock.now();
            }
            _loadErrorMessage = null;
            _updateDisplayList(animate: true);
            if (_isLoading) _setLoading(false);
            // An empty, unconfirmed cache must not erase a saved widget total.
            if (!snapshot.isFromCache ||
                snapshot.hasPendingWrites ||
                snapshot.expenses.isNotEmpty) {
              _hasWidgetData = true;
              _syncHomeWidgets();
            } else {
              _hasWidgetData = false;
            }
          },
          onError: (Object error) {
            _syncStatus = ExpenseSyncStatus.failed;
            _loadErrorMessage =
                'Não foi possível carregar os lançamentos. Confira sua conexão e tente novamente.';
            _isListening = false;
            _setLoading(false);
          },
        );

    _recurringExpensesSubscription?.cancel();
    _recurringExpensesSubscription = _recurringRepository
        .getRecurringExpensesStream(userId)
        .listen(
          (recurring) {
            _recurringExpenses = recurring;
            checkAndCreateRecurringInstances(userId);
            notifyListeners();
          },
          onError: (Object error) {
            _loadErrorMessage =
                'Não foi possível carregar as recorrências. Confira sua conexão e tente novamente.';
            _isListening = false;
            _setLoading(false);
          },
        );

    _isListening = true;
  }

  Future<void> retryListenToExpenses(String userId) async {
    await Future.wait([
      _expensesSubscription?.cancel() ?? Future<void>.value(),
      _recurringExpensesSubscription?.cancel() ?? Future<void>.value(),
    ]);
    _expensesSubscription = null;
    _recurringExpensesSubscription = null;
    _isListening = false;
    _activeUserId = null;
    listenToExpenses(userId);
  }

  void _updateDisplayList({bool animate = true}) {
    List<Expense> newList = _searchAllPeriods
        ? (List.from(filteredExpenses)
            ..sort((a, b) => b.date.compareTo(a.date)))
        : List.from(monthlyFilteredExpenses);

    if (_searchQuery.isNotEmpty) {
      newList.retainWhere((exp) {
        final loc = exp.location != null ? _sanitize(exp.location!) : '';
        final mot = exp.motivation != null ? _sanitize(exp.motivation!) : '';
        return loc.contains(_searchQuery) || mot.contains(_searchQuery);
      });
    }

    if (!_enableIncomes) {
      newList.retainWhere((exp) => exp.isIncome != true);
    }

    _currentDisplayItems = List.unmodifiable(newList);
    notifyListeners();
  }

  Future<void> addExpense(String userId, Expense expense) async {
    final Expense effectiveExpense;
    if (expense.amountMinor == null) {
      final m = Money.fromNumWithHalfAwayFromZero(expense.amount);
      effectiveExpense = expense.copyWith(
        amountMinor: m.amountMinor,
        currency: 'BRL',
        moneyVersion: 1,
      );
    } else {
      effectiveExpense = expense;
    }
    await _repository.addExpense(userId, effectiveExpense);
  }

  Future<void> restoreExpense(String userId, Expense expense) async {
    await _repository.restoreExpense(userId, expense);
    if (expense.recurringExpenseId != null &&
        expense.recurringExpenseId!.isNotEmpty) {
      final dateKey = RecurrenceOccurrence.formatDateKey(expense.date);
      final occurrenceKey = RecurrenceOccurrence.generateKey(
        uid: userId,
        recurringExpenseId: expense.recurringExpenseId!,
        scheduledDateKey: dateKey,
      );
      final occurrence = RecurrenceOccurrence(
        occurrenceKey: occurrenceKey,
        recurringExpenseId: expense.recurringExpenseId!,
        scheduledDateKey: dateKey,
        scheduledDateOriginal: expense.date,
        expenseIds: [if (expense.id != null) expense.id!],
        state: OccurrenceState.materialized,
        engineVersion: 1,
      );
      await _occurrenceRepository.saveOccurrence(userId, occurrence);
    }
  }

  Future<OperationResult<List<Expense>>> addInstallmentExpenses(
    String userId,
    Expense baseExpense,
    int installments,
    bool startNextMonth, {
    String? operationId,
  }) async {
    try {
      final calculation = InstallmentCalculator.calculate(
        baseExpense: baseExpense,
        count: installments,
        startNextMonth: startNextMonth,
        operationId: operationId,
      );

      await _repository.addExpensesBatch(userId, calculation.expenses);

      return OperationResult.completed(
        data: calculation.expenses,
        count: calculation.expenses.length,
        affectedIds: calculation.expenses.map((e) => e.id ?? '').toList(),
      );
    } catch (e) {
      return OperationResult.failed(
        safeError: 'Não foi possível gerar as parcelas. Tente novamente.',
      );
    }
  }

  List<Expense> getRelatedInstallments(String groupId) {
    final list = _allExpenses
        .where((e) => e.installmentGroupId == groupId)
        .toList();
    list.sort((a, b) => a.date.compareTo(b.date));
    return list;
  }

  Future<void> updateExpense(String userId, Expense expense) async {
    await _repository.updateExpense(userId, expense);
  }

  Future<void> deleteExpense(String userId, String expenseId) async {
    Expense? expense;
    for (final item in _allExpenses) {
      if (item.id == expenseId) {
        expense = item;
        break;
      }
    }
    expense ??= await _repository.getExpenseById(userId, expenseId);
    if (expense == null) {
      throw StateError('O lançamento não foi encontrado. Atualize a lista.');
    }
    await _deleteExpenseRecord(userId, expense);
  }

  Future<void> _deleteExpenseRecord(String userId, Expense expense) async {
    if (expense.recurringExpenseId != null &&
        expense.recurringExpenseId!.isNotEmpty) {
      await _trashRepository.moveRecurringExpense(userId, expense.id!);
    } else {
      await _trashRepository.move(
        userId,
        collection: 'expenses',
        ids: [expense.id!],
        title: expense.motivation?.trim().isNotEmpty == true
            ? expense.motivation!
            : 'Lançamento',
      );
    }
  }

  Future<void> deleteInstallmentGroup(String userId, String groupId) async {
    final expensesToDelete = await _repository.getExpensesForInstallmentGroup(
      userId,
      groupId,
    );

    final futures = expensesToDelete.map((expense) {
      if (expense.id != null) {
        return _deleteExpenseRecord(userId, expense);
      }
      return Future.value();
    });
    await Future.wait(futures);
  }

  Future<void> addRecurringExpense(
    String userId,
    RecurringExpense expense,
  ) async {
    final RecurringExpense effectiveExpense;
    if (expense.amountMinor == null) {
      final m = Money.fromNumWithHalfAwayFromZero(expense.amount);
      effectiveExpense = expense.copyWith(
        amountMinor: m.amountMinor,
        currency: 'BRL',
        moneyVersion: 1,
      );
    } else {
      effectiveExpense = expense;
    }
    await _recurringRepository.addRecurringExpense(userId, effectiveExpense);
  }

  Future<void> updateRecurringExpense(
    String userId,
    RecurringExpense expense,
  ) async {
    await _recurringRepository.updateRecurringExpense(
      userId,
      expense.copyWith(
        generationRevision: (expense.generationRevision ?? 0) + 1,
      ),
    );
  }

  Future<RecurringDeleteSnapshot?> deleteRecurringExpense(
    String userId,
    String expenseId, {
    int deleteMode = 0,
    RecurrenceDeleteMode? mode,
  }) async {
    final effectiveMode =
        mode ??
        (deleteMode == 1
            ? RecurrenceDeleteMode.futureOnly
            : deleteMode == 2
            ? RecurrenceDeleteMode.all
            : RecurrenceDeleteMode.onlyRule);

    final rule = _recurringExpenses.firstWhere(
      (r) => r.id == expenseId,
      orElse: () => RecurringExpense(
        id: expenseId,
        amount: 0,
        frequency: RecurrenceFrequency.monthly,
        startDate: DateTime.now(),
      ),
    );

    final linkedExpenses = effectiveMode == RecurrenceDeleteMode.onlyRule
        ? <Expense>[]
        : await _repository.getExpensesForRecurringRule(userId, expenseId);
    final result = await _recurrenceDeletionService.deleteRule(
      userId: userId,
      rule: rule,
      mode: effectiveMode,
      allExpenses: linkedExpenses,
    );

    return result.data;
  }

  Future<void> undoDeleteRecurringExpense(
    String userId,
    RecurringDeleteSnapshot snapshot,
  ) async {
    await _recurrenceDeletionService.undoDelete(
      userId: userId,
      snapshot: snapshot,
    );
  }

  Future<void> restoreRecurringExpense(
    String userId,
    RecurringExpense expense,
  ) async {
    await _recurringRepository.restoreRecurringExpense(userId, expense);
  }

  Future<void> checkAndCreateRecurringInstances(String userId) async {
    await _generationCoordinator.synchronize(userId, _recurringExpenses);
  }

  Future<bool> exportExpensesToCsv(
    BuildContext context,
    DateTime? start,
    DateTime? end,
  ) async {
    _setExportingCsv(true);
    try {
      return await _transferService.exportCsv(
        context,
        _activeUserId,
        _allExpenses,
        start,
        end,
      );
    } finally {
      _setExportingCsv(false);
    }
  }

  Future<void> exportExpensesToPdf(
    BuildContext context,
    DateTime? start,
    DateTime? end,
    AnalysisViewModel analysisViewModel,
    CategoryViewModel categoryViewModel,
  ) async {
    _setExportingPdf(true);
    try {
      await _transferService.exportPdf(
        context,
        _activeUserId,
        _allExpenses,
        start,
        end,
        analysisViewModel,
        categoryViewModel,
      );
    } finally {
      _setExportingPdf(false);
    }
  }

  Future<int> importExpensesFromCsv(
    String userId, {
    BuildContext? context,
    String? rawCsvContent,
    String? fileName,
  }) async {
    _setImportingCsv(true);
    try {
      final existingExpenses = await _repository.getAllPaged(
        userId,
        requireServer: true,
      );
      if (context != null && !context.mounted) return 0;
      return await _transferService.importCsv(
        userId,
        existingExpenses,
        context: context,
        rawCsvContent: rawCsvContent,
        fileName: fileName,
      );
    } finally {
      _setImportingCsv(false);
    }
  }

  Future<int> importAllExpensesFromJson(String userId) async {
    _setLoading(true);
    try {
      return await _transferService.importLegacyJson(userId);
    } finally {
      _setLoading(false);
    }
  }

  List<String> getUniqueLocationsForCategory(String? categoryId, String query) {
    if (categoryId == null || query.isEmpty) return [];

    final locations = _allExpenses.where(
      (exp) =>
          exp.categoryId == categoryId &&
          exp.location != null &&
          exp.location!.isNotEmpty,
    );

    if (locations.isEmpty) return [];

    final frequencyMap = <String, int>{};
    for (var exp in locations) {
      frequencyMap[exp.location!] = (frequencyMap[exp.location!] ?? 0) + 1;
    }

    final queryLower = query.toLowerCase();
    final filteredLocations = frequencyMap.entries.where((entry) {
      return entry.key
          .toLowerCase()
          .split(' ')
          .any((word) => word.startsWith(queryLower));
    });

    final sortedLocations = filteredLocations.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return sortedLocations.map((e) => e.key).take(3).toList();
  }

  List<String> getUniqueLocationsForIncome(String query) {
    if (query.isEmpty) return [];

    final locations = _allExpenses.where(
      (exp) =>
          exp.isIncome == true &&
          exp.location != null &&
          exp.location!.isNotEmpty,
    );

    if (locations.isEmpty) return [];

    final frequencyMap = <String, int>{};
    for (var exp in locations) {
      frequencyMap[exp.location!] = (frequencyMap[exp.location!] ?? 0) + 1;
    }

    final queryLower = query.toLowerCase();
    final filteredLocations = frequencyMap.entries.where((entry) {
      return entry.key
          .toLowerCase()
          .split(' ')
          .any((word) => word.startsWith(queryLower));
    });

    final sortedLocations = filteredLocations.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return sortedLocations.map((e) => e.key).take(3).toList();
  }

  List<String> getUniqueMotivationsForCategory(
    String? categoryId,
    String query,
  ) {
    if (categoryId == null || query.isEmpty) return [];

    final motivations = _allExpenses.where(
      (exp) =>
          exp.categoryId == categoryId &&
          exp.motivation != null &&
          exp.motivation!.isNotEmpty,
    );

    if (motivations.isEmpty) return [];

    final frequencyMap = <String, int>{};
    for (var exp in motivations) {
      frequencyMap[exp.motivation!] = (frequencyMap[exp.motivation!] ?? 0) + 1;
    }

    final queryLower = query.toLowerCase();
    final filteredMotivations = frequencyMap.entries.where((entry) {
      return entry.key
          .toLowerCase()
          .split(' ')
          .any((word) => word.startsWith(queryLower));
    });

    final sortedMotivations = filteredMotivations.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return sortedMotivations.map((e) => e.key).take(3).toList();
  }

  List<String> getUniqueMotivationsForIncome(String query) {
    if (query.isEmpty) return [];

    final motivations = _allExpenses.where(
      (exp) =>
          exp.isIncome == true &&
          exp.motivation != null &&
          exp.motivation!.isNotEmpty,
    );

    if (motivations.isEmpty) return [];

    final frequencyMap = <String, int>{};
    for (var exp in motivations) {
      frequencyMap[exp.motivation!] = (frequencyMap[exp.motivation!] ?? 0) + 1;
    }

    final queryLower = query.toLowerCase();
    final filteredMotivations = frequencyMap.entries.where((entry) {
      return entry.key
          .toLowerCase()
          .split(' ')
          .any((word) => word.startsWith(queryLower));
    });

    final sortedMotivations = filteredMotivations.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return sortedMotivations.map((e) => e.key).take(3).toList();
  }

  void clearData() {
    _hasWidgetData = false;
    _expensesSubscription?.cancel();
    _recurringExpensesSubscription?.cancel();
    _allExpenses = [];
    _currentDisplayItems = [];
    _recurringExpenses = [];
    _loadErrorMessage = null;
    _syncStatus = ExpenseSyncStatus.loading;
    _lastServerConfirmation = null;
    _selectedCategoryIds = [];
    _isListening = false;
    _activeUserId = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _activeUserId = null;
    _hasWidgetData = false;
    _expensesSubscription?.cancel();
    _recurringExpensesSubscription?.cancel();
    super.dispose();
  }
}

final recurrenceServiceProvider = Provider<RecurrenceService>((ref) {
  return RecurrenceService(
    expenseRepository: ref.read(expenseRepositoryProvider),
    recurringRepository: ref.read(recurringExpenseRepositoryProvider),
    occurrenceRepository: ref.read(recurrenceOccurrenceRepositoryProvider),
    committer: FirestoreRecurrenceCommitter(),
  );
});

final recurrenceDeletionServiceProvider = Provider<RecurrenceDeletionService>((
  ref,
) {
  return RecurrenceDeletionService(
    recurringRepository: ref.read(recurringExpenseRepositoryProvider),
    expenseRepository: ref.read(expenseRepositoryProvider),
    occurrenceRepository: ref.read(recurrenceOccurrenceRepositoryProvider),
  );
});

final expenseViewModelProvider = ChangeNotifierProvider<ExpenseViewModel>(
  (ref) => ExpenseViewModel(
    repository: ref.read(expenseRepositoryProvider),
    recurringRepository: ref.read(recurringExpenseRepositoryProvider),
    occurrenceRepository: ref.read(recurrenceOccurrenceRepositoryProvider),
    recurrenceService: ref.read(recurrenceServiceProvider),
    recurrenceDeletionService: ref.read(recurrenceDeletionServiceProvider),
    importService: ref.read(importServiceProvider),
    dataImportService: DataImportService(
      expenseRepository: ref.read(expenseRepositoryProvider),
    ),
  ),
);
