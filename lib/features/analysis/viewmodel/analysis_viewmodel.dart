import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:passfin/core/models/expense_model.dart';
import 'package:passfin/core/money/money.dart';
import 'package:passfin/core/time/app_clock.dart';
import 'package:passfin/core/time/date_range.dart';
import 'package:passfin/features/analysis/domain/analysis_calculator.dart';
import 'package:passfin/features/analysis/domain/analysis_query.dart';
import 'package:passfin/features/analysis/domain/analysis_snapshot.dart';
import 'package:passfin/features/category/viewmodel/category_viewmodel.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';

class AnalysisViewModel extends ChangeNotifier {
  CategoryViewModel _categoryViewModel;
  ExpenseViewModel _expenseViewModel;
  final AppClock _clock;

  DateTime? _selectedMonthForCategory;
  int _trendMonthsCount = 3;

  AnalysisSnapshot? _cachedCurrentSnapshot;
  List<Expense>? _cachedExpenses;
  AnalysisSnapshot? _cachedLastMonthSnapshot;
  AnalysisSnapshot? _cachedTrendSnapshot;

  AnalysisViewModel({
    required this._categoryViewModel,
    required this._expenseViewModel,
    this._clock = const SystemAppClock(),
  }) {
    _categoryViewModel.addListener(_onDependencyChanged);
    _expenseViewModel.addListener(_onDependencyChanged);
    final now = _clock.now();
    _selectedMonthForCategory = DateTime(now.year, now.month);
  }

  CategoryViewModel get categoryViewModel => _categoryViewModel;
  ExpenseViewModel get expenseViewModel => _expenseViewModel;

  void updateDependencies({
    required CategoryViewModel categoryViewModel,
    required ExpenseViewModel expenseViewModel,
  }) {
    bool changed = false;
    if (_categoryViewModel != categoryViewModel) {
      _categoryViewModel.removeListener(_onDependencyChanged);
      _categoryViewModel = categoryViewModel;
      _categoryViewModel.addListener(_onDependencyChanged);
      changed = true;
    }
    if (_expenseViewModel != expenseViewModel) {
      _expenseViewModel.removeListener(_onDependencyChanged);
      _expenseViewModel = expenseViewModel;
      _expenseViewModel.addListener(_onDependencyChanged);
      changed = true;
    }
    if (changed) {
      _invalidateSnapshots();
      notifyListeners();
    }
  }

  void _onDependencyChanged() {
    _invalidateSnapshots();
    notifyListeners();
  }

  void _invalidateSnapshots() {
    _cachedCurrentSnapshot = null;
    _cachedExpenses = null;
    _cachedLastMonthSnapshot = null;
    _cachedTrendSnapshot = null;
  }

  void resetToCurrentMonth() {
    final now = _clock.now();
    final currentMonth = DateTime(now.year, now.month);
    if (_selectedMonthForCategory != currentMonth) {
      _selectedMonthForCategory = currentMonth;
      _invalidateSnapshots();
      notifyListeners();
    }
  }

  List<Expense> get allExpenses => _cachedExpenses ??= List.unmodifiable(
    List<Expense>.from(_expenseViewModel.allExpenses)
      ..sort((a, b) => a.date.compareTo(b.date)),
  );

  bool get isLoading =>
      _categoryViewModel.isLoading || _expenseViewModel.isLoading;

  DateTime? get selectedMonthForCategory => _selectedMonthForCategory;
  int get trendMonthsCount => _trendMonthsCount;

  void setSelectedMonthForCategory(DateTime? month) {
    if (_selectedMonthForCategory != month) {
      _selectedMonthForCategory = month;
      _invalidateSnapshots();
      notifyListeners();
    }
  }

  void setTrendMonthsCount(int count) {
    if (_trendMonthsCount != count) {
      _trendMonthsCount = count;
      _cachedTrendSnapshot = null;
      notifyListeners();
    }
  }

  DateTime get _effectiveReferenceMonth {
    if (_selectedMonthForCategory != null) {
      return _selectedMonthForCategory!;
    }
    final now = _clock.now();
    return DateTime(now.year, now.month);
  }

  DateRange get selectedMonthRange {
    final target = _effectiveReferenceMonth;
    return DateRange.fromMonth(target.year, target.month);
  }

  DateRange get lastMonthRange {
    final target = _effectiveReferenceMonth;
    return DateRange.fromMonth(target.year, target.month - 1);
  }

  AnalysisQuery get currentQuery =>
      AnalysisQuery.forMonth(_effectiveReferenceMonth);

  AnalysisSnapshot get currentSnapshot {
    return _cachedCurrentSnapshot ??= AnalysisCalculator.calculate(
      query: currentQuery,
      expenses: allExpenses,
      categories: _categoryViewModel.categories,
      capturedAt: _clock.now(),
    );
  }

  AnalysisSnapshot get selectedMonthSnapshot => currentSnapshot;

  AnalysisSnapshot get trendSnapshot {
    return _cachedTrendSnapshot ??= AnalysisCalculator.calculate(
      query: AnalysisQuery.forTrend(
        referenceMonth: _effectiveReferenceMonth,
        monthsCount: _trendMonthsCount,
      ),
      expenses: allExpenses,
      categories: _categoryViewModel.categories,
      capturedAt: _clock.now(),
    );
  }

  AnalysisSnapshot get lastMonthSnapshot {
    return _cachedLastMonthSnapshot ??= AnalysisCalculator.calculate(
      query: AnalysisQuery(range: lastMonthRange),
      expenses: allExpenses,
      categories: _categoryViewModel.categories,
      capturedAt: _clock.now(),
    );
  }

  double get totalOverall {
    final totalMinor = allExpenses
        .where((exp) => exp.isIncome != true)
        .fold<int>(0, (sum, item) => sum + item.money.amountMinor);
    return Money.fromCents(totalMinor).toDouble();
  }

  double get totalCurrentMonth =>
      selectedMonthSnapshot.totalExpenses.amountMinor / 100.0;

  double get incomesCurrentMonth =>
      selectedMonthSnapshot.totalIncomes.amountMinor / 100.0;

  double get balanceCurrentMonth =>
      selectedMonthSnapshot.balance.amountMinor / 100.0;

  double get averageMonthlyExpense =>
      trendSnapshot.averageMonthlyExpense.amountMinor / 100.0;

  double get lastMonthExpense =>
      lastMonthSnapshot.totalExpenses.amountMinor / 100.0;

  double get lastMonthIncome =>
      lastMonthSnapshot.totalIncomes.amountMinor / 100.0;

  double get lastMonthBalance => lastMonthSnapshot.balance.amountMinor / 100.0;

  double get percentageChangeFromLastMonth {
    final lastMonth = lastMonthExpense;
    final currentMonth = totalCurrentMonth;
    if (lastMonth == 0) return 0.0;
    return ((currentMonth - lastMonth) / lastMonth) * 100;
  }

  double get incomesPercentageChangeFromLastMonth {
    final lastMonth = lastMonthIncome;
    final currentMonth = incomesCurrentMonth;
    if (lastMonth == 0) return 0.0;
    return ((currentMonth - lastMonth) / lastMonth) * 100;
  }

  double get balancePercentageChangeFromLastMonth {
    final lastMonth = lastMonthBalance;
    final currentMonth = balanceCurrentMonth;
    if (lastMonth == 0) return 0.0;
    return ((currentMonth - lastMonth) / lastMonth.abs()) * 100;
  }

  List<DateTime> get availableMonthsForFilter {
    final now = _clock.now();
    final currentMonth = DateTime(now.year, now.month);
    final uniqueMonths = allExpenses
        .map((e) => DateTime(e.date.year, e.date.month))
        .toSet();
    uniqueMonths.add(currentMonth);
    final sortedMonths = uniqueMonths.toList();
    sortedMonths.sort((a, b) => b.compareTo(a));
    return sortedMonths;
  }

  @override
  void dispose() {
    _categoryViewModel.removeListener(_onDependencyChanged);
    _expenseViewModel.removeListener(_onDependencyChanged);
    super.dispose();
  }
}

final analysisViewModelProvider = ChangeNotifierProvider<AnalysisViewModel>(
  (ref) => AnalysisViewModel(
    categoryViewModel: ref.read(categoryViewModelProvider),
    expenseViewModel: ref.read(expenseViewModelProvider),
  ),
);
