import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:material_ui/material_ui.dart' hide DateUtils;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:passfin/app/navigation/app_destination.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/app/viewmodel/navigation_viewmodel.dart';
import 'package:passfin/app/utils/navigation_utils.dart';
import 'package:passfin/app/widgets/balance_card.dart';
import 'package:passfin/app/widgets/empty_state_widget.dart';
import 'package:passfin/app/widgets/responsive_center.dart';
import 'package:passfin/core/design_system/borders/app_borders.dart';
import 'package:passfin/core/design_system/colors/app_contrast.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_feedback_panel.dart';
import 'package:passfin/core/design_system/widgets/app_search_field.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/category/viewmodel/category_viewmodel.dart';
import 'package:passfin/features/expenses/view/add_expense_screen.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';

import '../widgets/category_filter_modal.dart';
import '../widgets/expense_actions_popup_menu.dart';
import '../widgets/expense_list.dart';
import '../widgets/expense_sync_indicator.dart';
import '../widgets/expenses_list_skeleton.dart';
import '../widgets/month_selector.dart';

class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({super.key});

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  bool _isSearching = false;
  int _summaryRefresh = 0;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authViewModel = ref.read(authViewModelProvider);
      if (authViewModel.currentUser != null) {
        ref
            .read(expenseViewModelProvider)
            .setEnableIncomes(
              authViewModel.currentUser!.enableIncomes ?? false,
            );
        ref
            .read(categoryViewModelProvider)
            .fetchCategories(authViewModel.currentUser!.id);
        ref
            .read(expenseViewModelProvider)
            .listenToExpenses(authViewModel.currentUser!.id);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleRefresh() async {
    final authViewModel = ref.read(authViewModelProvider);
    if (mounted && authViewModel.currentUser != null) {
      final userId = authViewModel.currentUser!.id;
      await Future.wait([
        ref.read(expenseViewModelProvider).retryListenToExpenses(userId),
        ref.read(categoryViewModelProvider).fetchCategories(userId),
      ]);
      if (mounted) setState(() => _summaryRefresh++);
    }
  }

  void _closeSearch() {
    setState(() {
      _isSearching = false;
      _searchController.clear();
    });
    ref.read(expenseViewModelProvider).setSearchQuery('');
  }

  void _showCategoryFilter() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: RoundedRectangleBorder(
        borderRadius: AppBorders.borderRadiusVerticalXL,
      ),
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (context) {
        return const CategoryFilterModal();
      },
      sheetAnimationStyle: AppAnimations.routeStyle(context),
    );
  }

  Widget _buildActiveFilterChips(
    BuildContext context,
    ExpenseViewModel expenseViewModel,
    CategoryViewModel categoryViewModel,
    ThemeData theme,
  ) {
    if (!expenseViewModel.hasActiveFilters) {
      return const SizedBox.shrink();
    }

    final chips = <Widget>[];

    if (expenseViewModel.filterIsIncome != null) {
      chips.add(
        InputChip(
          label: Text(
            expenseViewModel.filterIsIncome! ? 'Receitas' : 'Despesas',
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          deleteIcon: const Icon(Icons.close, size: 16),
          onDeleted: () => expenseViewModel.setTypeFilter(null),
          deleteIconColor: theme.colorScheme.primary,
        ),
      );
    }

    for (final catId in expenseViewModel.selectedCategoryIds) {
      final category = categoryViewModel.getCategoryById(catId);
      chips.add(
        InputChip(
          label: Text(
            category?.name ?? 'Categoria',
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          deleteIcon: const Icon(Icons.close, size: 16),
          onDeleted: () {
            final next = List<String>.from(expenseViewModel.selectedCategoryIds)
              ..remove(catId);
            expenseViewModel.setCategoryFilter(next);
          },
          deleteIconColor: theme.colorScheme.primary,
        ),
      );
    }

    if (_searchController.text.isNotEmpty) {
      chips.add(
        InputChip(
          label: Text(
            'Busca: "${_searchController.text}"',
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          deleteIcon: const Icon(Icons.close, size: 16),
          onDeleted: () {
            _searchController.clear();
            expenseViewModel.setSearchQuery('');
          },
          deleteIconColor: theme.colorScheme.primary,
        ),
      );
    }

    chips.add(
      ActionChip(
        avatar: Icon(
          Icons.clear_all_rounded,
          size: 16,
          color: theme.colorScheme.error,
        ),
        label: Text(
          'Limpar filtros',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.error,
            fontWeight: FontWeight.bold,
          ),
        ),
        onPressed: () {
          _searchController.clear();
          expenseViewModel.setSearchQuery('');
          expenseViewModel.clearFilters();
        },
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        0,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: chips
              .map(
                (c) => Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: c,
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filledPrimary = AppContrast.primaryWithWhiteText(
      theme.colorScheme.primary,
    );
    final expenseViewModel = ref.watch(expenseViewModelProvider);
    final categoryViewModel = ref.watch(categoryViewModelProvider);

    final authViewModel = ref.watch(authViewModelProvider);
    final enableIncomes = authViewModel.currentUser?.enableIncomes ?? false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(expenseViewModelProvider).setEnableIncomes(enableIncomes);
    });

    final bool isLoading =
        (expenseViewModel.isLoading || categoryViewModel.isInitialLoading);
    final currencyFormatter = NumberFormat.currency(
      locale: 'pt_BR',
      symbol: 'R\$',
    );

    final isFiltered =
        expenseViewModel.hasActiveFilters || expenseViewModel.searchAllPeriods;
    final rawPeriod = DateFormat(
      "MMMM 'de' yyyy",
      'pt_BR',
    ).format(expenseViewModel.selectedMonth);
    final formattedPeriod = rawPeriod.isNotEmpty
        ? '${rawPeriod[0].toUpperCase()}${rawPeriod.substring(1)}'
        : rawPeriod;

    Widget body = RefreshIndicator(
      onRefresh: _handleRefresh,
      color: theme.colorScheme.primary,
      backgroundColor: theme.colorScheme.surface,
      strokeWidth: 2.5,
      child: ResponsiveCenter(
        maxWidth: 1200,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            SliverList(
              delegate: SliverChildListDelegate([
                MonthSelector(
                  selectedMonth: expenseViewModel.selectedMonth,
                  isAllPeriods: expenseViewModel.searchAllPeriods,
                  onMonthChanged: (newMonth) {
                    expenseViewModel.setSelectedMonth(newMonth);
                  },
                  onAllPeriodsChanged: (isAll) {
                    expenseViewModel.setSearchAllPeriods(isAll);
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: ExpenseSyncIndicator(
                    status: expenseViewModel.syncStatus,
                    onRetry: () {
                      final userId = authViewModel.currentUser?.id;
                      if (userId != null) {
                        expenseViewModel.retryListenToExpenses(userId);
                      }
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(
                      'summary_${expenseViewModel.selectedMonth}_${expenseViewModel.searchAllPeriods}_$_summaryRefresh',
                    ),
                    tween: Tween<double>(
                      begin: 0,
                      end: enableIncomes
                          ? expenseViewModel.currentMonthBalance
                          : expenseViewModel.currentMonthTotal,
                    ),
                    duration: AppAnimations.durationFor(
                      context,
                      AppAnimations.durationSlow,
                    ),
                    curve: AppAnimations.curve,
                    builder: (context, value, child) {
                      final primaryHue = HSLColor.fromColor(
                        theme.colorScheme.primary,
                      ).hue;
                      final isGreenish = primaryHue >= 70 && primaryHue <= 160;
                      final isReddish = primaryHue >= 330 || primaryHue <= 20;
                      final incomeIconColor = isGreenish
                          ? Colors.white
                          : AppContrast.accentOnSurface(
                              Colors.greenAccent[400]!,
                              filledPrimary,
                              isDark: true,
                            );
                      final expenseIconColor = isReddish
                          ? Colors.white
                          : AppContrast.accentOnSurface(
                              theme.colorScheme.error,
                              filledPrimary,
                              isDark: true,
                            );

                      return BalanceCard(
                        title: isFiltered
                            ? (enableIncomes
                                  ? 'Saldo filtrado'
                                  : 'Total filtrado')
                            : (enableIncomes ? 'Saldo do mês' : 'Total do mês'),
                        period: expenseViewModel.searchAllPeriods
                            ? 'Todo o período'
                            : formattedPeriod,
                        totalValue: value,
                        backgroundColor: filledPrimary,
                        foregroundColor: Colors.white,
                        isCompact: enableIncomes,
                        subtitle: enableIncomes
                            ? Padding(
                                padding: const EdgeInsets.only(
                                  top: AppSpacing.xs,
                                ),
                                child: Wrap(
                                  spacing: AppSpacing.lg,
                                  runSpacing: AppSpacing.xs,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.arrow_circle_up_rounded,
                                          color: incomeIconColor,
                                          size: 18,
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerLeft,
                                            child: Text(
                                              'Receitas: ${currencyFormatter.format(expenseViewModel.currentMonthIncomeTotal)}',
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.arrow_circle_down_rounded,
                                          color: expenseIconColor,
                                          size: 18,
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.centerLeft,
                                            child: Text(
                                              'Despesas: ${currencyFormatter.format(expenseViewModel.currentMonthTotal)}',
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              )
                            : null,
                      );
                    },
                  ),
                ),
                _buildActiveFilterChips(
                  context,
                  expenseViewModel,
                  categoryViewModel,
                  theme,
                ),
                const SizedBox(height: AppSpacing.md),
              ]),
            ),
            if (isLoading)
              const ExpensesListSkeleton()
            else if ((expenseViewModel.loadErrorMessage != null ||
                    categoryViewModel.errorMessage != null) &&
                expenseViewModel.allExpenses.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: AppFeedbackPanel(
                  title: 'Falha ao carregar lançamentos',
                  message:
                      expenseViewModel.loadErrorMessage ??
                      categoryViewModel.errorMessage!,
                  type: AppFeedbackType.error,
                  actionLabel: 'Tentar novamente',
                  onAction: () {
                    final userId = ref
                        .read(authViewModelProvider)
                        .currentUser
                        ?.id;
                    if (userId != null) {
                      ref
                          .read(expenseViewModelProvider)
                          .retryListenToExpenses(userId);
                      ref
                          .read(categoryViewModelProvider)
                          .fetchCategories(userId);
                    }
                  },
                ),
              )
            else if (expenseViewModel.currentDisplayItems.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyStateWidget(
                  icon: expenseViewModel.hasActiveFilters
                      ? Icons.filter_alt_off_rounded
                      : Icons.money_off_rounded,
                  message: expenseViewModel.hasActiveFilters
                      ? 'Nenhum lançamento encontrado para os filtros aplicados.'
                      : (enableIncomes
                            ? 'Nenhum lançamento encontrado neste período.'
                            : 'Nenhuma despesa encontrada neste período.'),
                  buttonText: expenseViewModel.hasActiveFilters
                      ? 'Limpar filtros'
                      : (enableIncomes ? 'Novo lançamento' : 'Nova despesa'),
                  onButtonPressed: () {
                    if (expenseViewModel.hasActiveFilters) {
                      _searchController.clear();
                      expenseViewModel.setSearchQuery('');
                      expenseViewModel.clearFilters();
                    } else {
                      NavigationUtils.push(context, const AddExpenseScreen());
                    }
                  },
                ),
              )
            else
              ExpenseList(
                key: ValueKey(
                  '${expenseViewModel.selectedMonth}_${expenseViewModel.searchAllPeriods}',
                ),
                monthlyExpenses: expenseViewModel.currentDisplayItems,
              ),
          ],
        ),
      ),
    );

    final isActive = ref.watch(
      navigationViewModelProvider.select(
        (v) => v.currentDestination == AppDestination.expenses,
      ),
    );
    ref
        .read(navigationViewModelProvider)
        .setTabHandlesBack(AppDestination.expenses, _isSearching);

    return PopScope(
      canPop: !(isActive && _isSearching),
      onPopInvokedWithResult: (didPop, result) {
        if (didPop || !isActive) return;
        _closeSearch();
      },
      child: AppPageScaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          leading: _isSearching
              ? IconButton(
                  icon: const Icon(Icons.arrow_back),
                  tooltip: 'Fechar busca',
                  onPressed: _closeSearch,
                )
              : null,
          title: AnimatedSwitcher(
            duration: AppAnimations.durationFor(
              context,
              const Duration(milliseconds: 300),
            ),
            transitionBuilder: (child, animation) =>
                FadeTransition(opacity: animation, child: child),
            child: _isSearching
                ? AppSearchField(
                    controller: _searchController,
                    hint: 'Buscar despesas...',
                    onChanged: expenseViewModel.setSearchQuery,
                    onClear: () {
                      _searchController.clear();
                      expenseViewModel.setSearchQuery('');
                    },
                  )
                : Text(
                    enableIncomes ? 'Lançamentos' : 'Despesas',
                    key: const ValueKey('titleText'),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
          actions: [
            if (!_isSearching)
              IconButton(
                tooltip: 'Buscar',
                icon: Icon(
                  Icons.search_rounded,
                  color: theme.colorScheme.onSurface,
                ),
                onPressed: () {
                  setState(() {
                    _isSearching = true;
                  });
                },
              ),
            if (!_isSearching)
              IconButton(
                tooltip: expenseViewModel.hasActiveFilters
                    ? 'Filtrar, filtros ativos'
                    : 'Filtrar',
                icon: Badge(
                  isLabelVisible: expenseViewModel.hasActiveFilters,
                  smallSize: 8,
                  child: Icon(
                    Icons.filter_list_rounded,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                onPressed: _showCategoryFilter,
              ),
            if (!_isSearching) const ExpenseActionsPopupMenu(),
          ],
          bottom: PreferredSize(
            preferredSize: Size.fromHeight(
              (_isSearching ? 56.0 : 0.0) +
                  (expenseViewModel.isImportingCsv ||
                          expenseViewModel.isExportingCsv ||
                          expenseViewModel.isExportingPdf
                      ? 4.0
                      : 0.0),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSize(
                  duration: AppAnimations.durationFor(
                    context,
                    const Duration(milliseconds: 300),
                  ),
                  child: _isSearching
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: 8,
                          ),
                          alignment: Alignment.centerLeft,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                ChoiceChip(
                                  label: Text(
                                    'Mês Atual',
                                    style: TextStyle(
                                      color: !expenseViewModel.searchAllPeriods
                                          ? theme.colorScheme.onPrimary
                                          : theme.colorScheme.primary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  selected: !expenseViewModel.searchAllPeriods,
                                  selectedColor: theme.colorScheme.primary,
                                  backgroundColor: theme.colorScheme.surface,
                                  side: BorderSide(
                                    color: theme.colorScheme.primary,
                                  ),
                                  showCheckmark: false,
                                  onSelected: (val) {
                                    if (val) {
                                      expenseViewModel.setSearchAllPeriods(
                                        false,
                                      );
                                    }
                                  },
                                  shape: RoundedRectangleBorder(
                                    borderRadius: AppBorders.borderRadiusXL,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                ChoiceChip(
                                  label: Text(
                                    'Todo o Período',
                                    style: TextStyle(
                                      color: expenseViewModel.searchAllPeriods
                                          ? theme.colorScheme.onPrimary
                                          : theme.colorScheme.primary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  selected: expenseViewModel.searchAllPeriods,
                                  selectedColor: theme.colorScheme.primary,
                                  backgroundColor: theme.colorScheme.surface,
                                  side: BorderSide(
                                    color: theme.colorScheme.primary,
                                  ),
                                  showCheckmark: false,
                                  onSelected: (val) {
                                    if (val) {
                                      expenseViewModel.setSearchAllPeriods(
                                        true,
                                      );
                                    }
                                  },
                                  shape: RoundedRectangleBorder(
                                    borderRadius: AppBorders.borderRadiusXL,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                if (expenseViewModel.isImportingCsv ||
                    expenseViewModel.isExportingCsv ||
                    expenseViewModel.isExportingPdf)
                  const LinearProgressIndicator(),
              ],
            ),
          ),
        ),
        body: SafeArea(child: body),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: 'fab_expenses',
          onPressed: () {
            HapticFeedback.lightImpact();
            NavigationUtils.push(context, const AddExpenseScreen());
          },
          icon: const Icon(Icons.add_rounded),
          label: Text(enableIncomes ? "Novo Lançamento" : "Nova Despesa"),
          shape: RoundedRectangleBorder(
            borderRadius: AppBorders.borderRadiusXXL,
          ),
          backgroundColor: filledPrimary,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
      ),
    );
  }
}
