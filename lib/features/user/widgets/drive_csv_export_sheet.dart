import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/core/design_system/borders/app_borders.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/theme/app_semantic_colors.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/services/csv_service.dart';
import 'package:passfin/core/services/drive_service.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/category/viewmodel/category_viewmodel.dart';
import 'package:passfin/features/credentials/viewmodel/credential_viewmodel.dart';
import 'package:passfin/features/expenses/repository/expense_repository.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';
import 'package:path_provider/path_provider.dart';

import '../application/drive_csv_export_service.dart';

void showDriveCsvExportSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => const DriveCsvExportSheet(),
    sheetAnimationStyle: AppAnimations.routeStyle(context),
  );
}

class DriveCsvExportSheet extends ConsumerStatefulWidget {
  const DriveCsvExportSheet({super.key});

  @override
  ConsumerState<DriveCsvExportSheet> createState() =>
      _DriveCsvExportSheetState();
}

class _DriveCsvExportSheetState extends ConsumerState<DriveCsvExportSheet> {
  final _selected = <String, bool>{
    'Despesas': true,
    'Despesas Recorrentes': true,
    'Credenciais': false,
    'Categorias': true,
  };
  bool _isExporting = false;

  List<DriveCsvExport> _exports() {
    final csv = CsvService();
    final userId = ref.read(authViewModelProvider).currentUser?.id;
    final expenses = ref.read(expenseRepositoryProvider);
    final recurring = ref.read(expenseViewModelProvider);
    final credentials = ref.read(credentialViewModelProvider);
    final categories = ref.read(categoryViewModelProvider);
    final all = <DriveCsvExport>[
      (
        label: 'Despesas',
        fileName: 'despesas_backup.csv',
        content: () async {
          if (userId == null) {
            throw StateError('Entre na sua conta para exportar.');
          }
          return csv.generateExpensesCsvString(
            await expenses.getAllPaged(userId, requireServer: true),
          );
        },
      ),
      (
        label: 'Despesas Recorrentes',
        fileName: 'despesas_recorrentes_backup.csv',
        content: () async =>
            csv.generateRecurringExpensesCsvString(recurring.recurringExpenses),
      ),
      (
        label: 'Credenciais',
        fileName: 'credenciais_backup.csv',
        content: () async {
          return csv.generateCredentialsCsvString(
            credentials.allCredentials,
            (credential) => credentials.decryptPassword(
              credential.encryptedPassword,
              recordId: credential.id,
            ),
          );
        },
      ),
      (
        label: 'Categorias',
        fileName: 'categorias_backup.csv',
        content: () async =>
            csv.generateCategoriesCsvString(categories.categories),
      ),
    ];
    return all.where((export) => _selected[export.label]!).toList();
  }

  Future<void> _export() async {
    setState(() => _isExporting = true);
    try {
      final exports = _exports();
      final failed = await uploadCsvExports(
        drive: DriveService(),
        directory: await getTemporaryDirectory(),
        exports: exports,
      );
      if (!mounted) return;
      final saved = exports.length - failed.length;
      if (failed.isEmpty) {
        SnackbarService.showSuccess(
          context,
          'Backup de $saved arquivo(s) concluído na pasta Backup do Drive!',
        );
      } else {
        SnackbarService.showError(
          context,
          '$saved arquivo(s) salvo(s). Falha em: ${failed.join(', ')}.',
        );
      }
    } on DriveAuthorizationCancelled {
      return;
    } catch (_) {
      if (mounted) {
        SnackbarService.showError(
          context,
          'Não foi possível concluir o backup. Tente novamente.',
        );
      }
    } finally {
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = theme.extension<AppSemanticColors>();

    return PopScope(
      canPop: !_isExporting,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Backup no Google Drive',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Selecione os dados que deseja exportar em formato CSV diretamente para o seu Drive.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              for (final label in _selected.keys)
                CheckboxListTile(
                  title: Text(
                    label,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  value: _selected[label],
                  onChanged: _isExporting
                      ? null
                      : (value) =>
                            setState(() => _selected[label] = value ?? false),
                ),
              if (_selected['Credenciais']!)
                Container(
                  margin: const EdgeInsets.only(top: AppSpacing.sm),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: semantic?.warningContainer,
                    borderRadius: AppBorders.borderRadiusM,
                  ),
                  child: Text(
                    'O arquivo CSV inclui as senhas em texto legível. Compartilhe somente com um destino confiável e apague a cópia quando terminar.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: semantic?.onWarningContainer,
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Iniciar Backup',
                isFullWidth: true,
                isLoading: _isExporting,
                onPressed: _selected.containsValue(true) ? _export : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
