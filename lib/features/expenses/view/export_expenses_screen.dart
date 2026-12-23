import 'package:passfin/app/widgets/date_picker_field.dart';
import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/analysis/viewmodel/analysis_viewmodel.dart';
import 'package:passfin/features/category/viewmodel/category_viewmodel.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';

class ExportExpensesScreen extends ConsumerStatefulWidget {
  const ExportExpensesScreen({super.key});

  @override
  ConsumerState<ExportExpensesScreen> createState() =>
      _ExportExpensesScreenState();
}

class _ExportExpensesScreenState extends ConsumerState<ExportExpensesScreen> {
  late DateTime _endDate = DateUtils.dateOnly(DateTime.now());
  late DateTime _startDate = DateTime(_endDate.year, _endDate.month);
  ({bool all, String type})? _running;

  void _export(
    BuildContext context, {
    required bool all,
    required String type,
  }) async {
    final viewModel = ref.read(expenseViewModelProvider);
    final analysisViewModel = ref.read(analysisViewModelProvider);
    final categoryViewModel = ref.read(categoryViewModelProvider);
    final scaffoldContext = context;

    setState(() => _running = (all: all, type: type));
    try {
      if (type == 'csv') {
        final success = await viewModel.exportExpensesToCsv(
          scaffoldContext,
          all ? null : _startDate,
          all ? null : _endDate,
        );
        if (!scaffoldContext.mounted) return;
        if (success == true) {
          SnackbarService.showSuccess(
            scaffoldContext,
            'Arquivo CSV exportado com sucesso!',
          );
        } else if (success == false) {
          SnackbarService.showError(
            scaffoldContext,
            'Falha ao exportar arquivo.',
          );
        }
      } else if (type == 'pdf') {
        await viewModel.exportExpensesToPdf(
          scaffoldContext,
          all ? null : _startDate,
          all ? null : _endDate,
          analysisViewModel,
          categoryViewModel,
        );
      }
    } catch (e) {
      if (!scaffoldContext.mounted) return;
      SnackbarService.showError(scaffoldContext, 'Erro durante a exportação.');
    } finally {
      if (mounted) setState(() => _running = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isViewModelExporting = ref.watch(
      expenseViewModelProvider.select(
        (v) => v.isExportingCsv || v.isExportingPdf,
      ),
    );
    final isExporting = _running != null || isViewModelExporting;

    return AppPageScaffold(
      maxContentWidth: 760,
      appBar: AppBar(title: const Text('Exportar despesas')),
      body: AppAnimations.fadeInFromBottom(
        SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DatePickerField(
                  label: 'Início',
                  selectedDate: _startDate,
                  isEditing: !isExporting,
                  lastDate: _endDate,
                  onDateSelected: (date) => setState(() => _startDate = date),
                ),
                const SizedBox(height: AppSpacing.md),
                DatePickerField(
                  label: 'Fim',
                  selectedDate: _endDate,
                  isEditing: !isExporting,
                  firstDate: _startDate,
                  onDateSelected: (date) => setState(() => _endDate = date),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppButton(
                  onPressed: isExporting
                      ? null
                      : () => _export(context, all: false, type: 'csv'),
                  isLoading: _running == (all: false, type: 'csv'),
                  label: 'Exportar período (CSV)',
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  onPressed: isExporting
                      ? null
                      : () => _export(context, all: false, type: 'pdf'),
                  isLoading: _running == (all: false, type: 'pdf'),
                  label: 'Exportar período (PDF)',
                ),
                const SizedBox(height: AppSpacing.md),
                const Divider(),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  onPressed: isExporting
                      ? null
                      : () => _export(context, all: true, type: 'csv'),
                  isLoading: _running == (all: true, type: 'csv'),
                  label: 'Exportar histórico (CSV)',
                  variant: AppButtonVariant.outline,
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  onPressed: isExporting
                      ? null
                      : () => _export(context, all: true, type: 'pdf'),
                  isLoading: _running == (all: true, type: 'pdf'),
                  label: 'Exportar histórico (PDF)',
                  variant: AppButtonVariant.outline,
                ),
              ],
            ),
          ),
        ),

        context: context,
      ),
    );
  }
}
