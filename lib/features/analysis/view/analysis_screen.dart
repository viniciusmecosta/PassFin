import 'package:passfin/core/design_system/widgets/app_list_row.dart';
import 'package:passfin/core/design_system/widgets/app_sheet.dart';
import 'package:passfin/core/design_system/widgets/app_loading_shimmer.dart';
import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/core/design_system/borders/app_borders.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_feedback_panel.dart';
import 'package:passfin/core/services/csv_service.dart';
import 'package:passfin/core/services/pdf_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';

import '../viewmodel/analysis_viewmodel.dart';
import '../widgets/analysis_stats_overview_widget.dart';
import '../widgets/category_analysis_section_widget.dart';
import '../widgets/global_month_selector_widget.dart';
import '../widgets/monthly_trend_section_widget.dart';

class AnalysisScreen extends ConsumerStatefulWidget {
  const AnalysisScreen({super.key});

  @override
  ConsumerState<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends ConsumerState<AnalysisScreen> {
  final bool _isFirstLoad = true;
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(analysisViewModelProvider).resetToCurrentMonth();
      }
    });
  }

  Widget _buildAnimatedWidget(Widget child, int index) {
    if (_isFirstLoad) {
      return AppAnimations.fadeInFromBottom(
        child,
        delay: Duration(milliseconds: 100 * (index + 1)),

        context: context,
      );
    }
    return child;
  }

  void _showExportOptions(BuildContext context, AnalysisViewModel viewModel) {
    final theme = Theme.of(context);
    final snapshot = viewModel.currentSnapshot;
    final dateFormat = DateFormat('dd/MM/yyyy');
    final startDateStr = dateFormat.format(snapshot.query.range.startInclusive);
    final endDateStr = dateFormat.format(
      snapshot.query.range.endExclusive.subtract(
        const Duration(milliseconds: 1),
      ),
    );

    Widget option(
      BuildContext sheetContext, {
      required IconData icon,
      required String title,
      required String description,
      required Future<void> Function() export,
    }) {
      return AppListRow(
        onTap: () async {
          Navigator.of(sheetContext).pop();
          setState(() => _isExporting = true);
          await export();
          if (mounted) setState(() => _isExporting = false);
        },
        child: Row(
          children: [
            Icon(icon),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleSmall),
                  Text(
                    description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    showAppSheet<void>(
      context: context,
      builder: (ctx) => AppSheet(
        title: 'Exportar análise',
        subtitle: 'Período: $startDateStr até $endDateStr',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            option(
              ctx,
              icon: Icons.picture_as_pdf_outlined,
              title: 'Relatório em PDF',
              description: 'Documento consolidado pronto para impressão',
              export: () => PdfService().exportAnalysisPdf(
                context,
                viewModel,
                snapshot: snapshot,
              ),
            ),
            option(
              ctx,
              icon: Icons.table_chart_outlined,
              title: 'Planilha em CSV',
              description: 'Dados numéricos detalhados para Excel',
              export: () => CsvService().exportAnalysisCsv(
                context,
                viewModel,
                snapshot: snapshot,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _retry() async {
    final userId = ref.read(authViewModelProvider).currentUser?.id;
    if (userId == null) return;
    await ref
        .read(analysisViewModelProvider)
        .expenseViewModel
        .retryListenToExpenses(userId);
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = ref.watch(analysisViewModelProvider);
    final enableIncomes = ref.watch(
      authViewModelProvider.select(
        (v) => v.currentUser?.enableIncomes ?? false,
      ),
    );
    final theme = Theme.of(context);

    return AppPageScaffold(
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        title: Text(
          'Análise financeira',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.onSurface,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: _isExporting
              ? const LinearProgressIndicator()
              : const SizedBox(height: 4),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Exportar relatório',
            onPressed: _isExporting
                ? null
                : () => _showExportOptions(context, viewModel),
          ),
        ],
      ),
      body: SafeArea(
        child: viewModel.isLoading && viewModel.allExpenses.isEmpty
            ? AnalysisSkeleton(enableIncomes: enableIncomes)
            : viewModel.expenseViewModel.loadErrorMessage != null &&
                  viewModel.allExpenses.isEmpty
            ? AppFeedbackPanel(
                title: 'Não foi possível carregar a análise',
                message: viewModel.expenseViewModel.loadErrorMessage!,
                type: AppFeedbackType.error,
                actionLabel: 'Tentar novamente',
                onAction: _retry,
              )
            : RefreshIndicator(
                onRefresh: _retry,
                color: theme.colorScheme.primary,
                backgroundColor: theme.colorScheme.surface,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      sliver: SliverList(
                        delegate: SliverChildListDelegate([
                          _buildAnimatedWidget(
                            const GlobalMonthSelectorWidget(),
                            0,
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          _buildAnimatedWidget(
                            const AnalysisStatsOverviewWidget(),
                            0,
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          _buildAnimatedWidget(
                            const CategoryAnalysisSectionWidget(),
                            1,
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          _buildAnimatedWidget(
                            const MonthlyTrendSectionWidget(),
                            2,
                          ),
                          const SizedBox(height: AppSpacing.xxl),
                        ]),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class AnalysisSkeleton extends StatelessWidget {
  final bool enableIncomes;

  const AnalysisSkeleton({super.key, required this.enableIncomes});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget bar(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: AppBorders.borderRadiusCircular,
      ),
    );
    Widget card(double height, {bool chart = false}) => Container(
      height: height,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppBorders.borderRadiusL,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          bar(128, 14),
          const SizedBox(height: AppSpacing.md),
          bar(chart ? 84 : 160, 20),
          if (chart) ...[
            const SizedBox(height: AppSpacing.md),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest.withValues(alpha: .5),
                  borderRadius: AppBorders.borderRadiusM,
                ),
              ),
            ),
          ],
        ],
      ),
    );
    return Semantics(
      label: 'Carregando análise financeira',
      child: ExcludeSemantics(
        child: AppLoadingShimmer(
          child: CustomScrollView(
            physics: const NeverScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.all(AppSpacing.md),
                sliver: SliverList.list(
                  children: [
                    card(88),
                    const SizedBox(height: AppSpacing.xl),
                    card(enableIncomes ? 180 : 130),
                    const SizedBox(height: AppSpacing.xl),
                    card(250, chart: true),
                    const SizedBox(height: AppSpacing.xl),
                    card(250, chart: true),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
