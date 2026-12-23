import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/core/design_system/surfaces/app_surfaces.dart';
import 'package:passfin/core/design_system/widgets/app_form_section_heading.dart';
import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:passfin/app/utils/navigation_utils.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_status_badge.dart';
import 'package:passfin/core/models/document_model.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/documents/viewmodel/document_viewmodel.dart';
import 'package:passfin/features/documents/utils/document_expiry_helper.dart';
import 'package:passfin/features/documents/widgets/attachment_preview.dart';

import 'add_document_screen.dart';
import 'edit_document_screen.dart';

class DocumentDetailScreen extends ConsumerWidget {
  final Document document;

  const DocumentDetailScreen({super.key, required this.document});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewModel = ref.watch(documentViewModelProvider);
    final userId = ref.read(authViewModelProvider).currentUser!.id;
    final theme = Theme.of(context);
    final document =
        viewModel.allDocuments
            .expand((d) => [d, ...d.versions])
            .where((d) => d.id == this.document.id)
            .firstOrNull ??
        this.document;
    final expiry = DocumentExpiryHelper.calculate(document.expiryDate);
    final isHistoricalVersion =
        document.originalDocumentId != null &&
        document.versions.isEmpty &&
        !document.isPrincipal;

    return AppPageScaffold(
      maxContentWidth: 960,
      appBar: AppBar(
        title: Text(document.documentName),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Editar',
            onPressed: () => NavigationUtils.push(
              context,
              EditDocumentScreen(document: document),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add_box_outlined),
            tooltip: 'Nova Versão',
            onPressed: () => NavigationUtils.push(
              context,
              AddDocumentScreen(originalDocument: document, isNewVersion: true),
            ),
          ),
          IconButton(
            icon: Icon(Icons.delete_outline, color: theme.colorScheme.error),
            tooltip: isHistoricalVersion
                ? 'Mover esta versão para a lixeira'
                : 'Mover documento e histórico para a lixeira',
            onPressed: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text(
                    isHistoricalVersion
                        ? 'Mover esta versão para a lixeira'
                        : 'Mover documento e histórico para a lixeira',
                  ),
                  content: Text(
                    isHistoricalVersion
                        ? 'Esta versão e seus anexos poderão ser restaurados pela lixeira.'
                        : document.versions.isNotEmpty
                        ? 'O documento, suas ${document.versions.length} versões anteriores e os anexos poderão ser restaurados pela lixeira.'
                        : 'Este documento e seus anexos poderão ser restaurados pela lixeira.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      child: const Text('Cancelar'),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: theme.colorScheme.error,
                        foregroundColor: theme.colorScheme.onError,
                      ),
                      onPressed: () => Navigator.of(ctx).pop(true),
                      child: const Text('Excluir'),
                    ),
                  ],
                ),
                animationStyle: AppAnimations.routeStyle(context),
              );
              if (confirmed != true || !context.mounted) return;

              HapticFeedback.mediumImpact();
              final navigator = Navigator.of(context);
              final scaffoldContext = context;
              final success = isHistoricalVersion
                  ? await viewModel.deleteVersion(userId, document)
                  : await viewModel.deleteDocument(userId, document);
              if (!scaffoldContext.mounted) return;
              if (success) {
                SnackbarService.showSuccess(
                  scaffoldContext,
                  'Documento movido para a lixeira.',
                );
                navigator.pop();
              } else {
                SnackbarService.showError(
                  scaffoldContext,
                  viewModel.errorMessage ?? 'Erro ao excluir.',
                );
              }
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildSectionHeader(
              context,
              Icons.description_outlined,
              'DADOS DO DOCUMENTO',
            ),
            const SizedBox(height: AppSpacing.md),
            if (document.number != null && document.number!.isNotEmpty) ...[
              _DocumentInfo(
                label: 'Número',
                value: document.number!,
                action: IconButton(
                  tooltip: 'Copiar número',
                  icon: const Icon(Icons.copy_outlined),
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: document.number!),
                    );
                    if (context.mounted) {
                      SnackbarService.showSuccess(context, 'Número copiado!');
                    }
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            LayoutBuilder(
              builder: (context, constraints) {
                final fields = [
                  _DocumentInfo(
                    label: 'Data de expedição',
                    value: document.issueDate == null
                        ? 'Não informada'
                        : DateFormat('dd/MM/yyyy').format(document.issueDate!),
                  ),
                  _DocumentInfo(
                    label: 'Validade',
                    value: document.expiryDate == null
                        ? 'Não informada'
                        : '${DateFormat('dd/MM/yyyy').format(document.expiryDate!)}${expiry.variant == AppBadgeVariant.neutral ? '' : ' · ${expiry.label}'}',
                  ),
                ];
                if (constraints.maxWidth < 520 ||
                    MediaQuery.textScalerOf(context).scale(14) > 21) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      fields.first,
                      const SizedBox(height: AppSpacing.md),
                      fields.last,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: fields.first),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: fields.last),
                  ],
                );
              },
            ),
            if (document.additionalFields.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xl),
              _buildSectionHeader(
                context,
                Icons.list_alt_outlined,
                'CAMPOS ADICIONAIS',
              ),
              const SizedBox(height: AppSpacing.md),
              ...document.additionalFields.entries.map(
                (e) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: _DocumentInfo(label: e.key, value: e.value),
                ),
              ),
            ],
            if (document.attachments.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xl),
              _buildSectionHeader(context, Icons.attachment_outlined, 'ANEXOS'),
              const SizedBox(height: AppSpacing.md),
              ...document.attachments.map(
                (a) => _buildAttachmentItem(a, context, ref),
              ),
            ],
            if (document.versions.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xl),
              _buildSectionHeader(
                context,
                Icons.history_outlined,
                'VERSÕES ANTERIORES',
              ),
              const SizedBox(height: AppSpacing.md),
              _buildVersionsList(context, document, viewModel, userId),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(
    BuildContext context,
    IconData icon,
    String title,
  ) {
    return AppFormSectionHeading(title: title, icon: icon);
  }

  Widget _buildAttachmentItem(
    Attachment attachment,
    BuildContext context,
    WidgetRef ref,
  ) {
    final theme = Theme.of(context);
    final isPdf = attachment.type.contains('pdf');

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      decoration: AppSurfaces.panel(context),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            color: theme.colorScheme.surface,
            child: Row(
              children: [
                Icon(
                  isPdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    attachment.name,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  tooltip: 'Compartilhar ${attachment.name}',
                  icon: Icon(
                    Icons.share_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  onPressed: () async {
                    final viewModel = ref.read(documentViewModelProvider);
                    final scaffoldContext = context;
                    viewModel.clearErrorMessage();
                    await viewModel.shareAttachment(attachment);
                    if (scaffoldContext.mounted &&
                        viewModel.errorMessage != null) {
                      SnackbarService.showError(
                        scaffoldContext,
                        viewModel.errorMessage!,
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          Semantics(
            button: true,
            label: 'Abrir ${attachment.name}',
            child: InkWell(
              onTap: () async {
                final viewModel = ref.read(documentViewModelProvider);
                viewModel.clearErrorMessage();
                await viewModel.openFile(attachment);
                if (context.mounted && viewModel.errorMessage != null) {
                  SnackbarService.showError(context, viewModel.errorMessage!);
                }
              },
              child: SizedBox(
                height: 200,
                child: AttachmentPreview(
                  key: ValueKey(attachment.driveId),
                  attachment: attachment,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVersionsList(
    BuildContext context,
    Document document,
    DocumentViewModel viewModel,
    String userId,
  ) {
    final theme = Theme.of(context);
    return Container(
      decoration: AppSurfaces.panel(context),
      child: Column(
        children: document.versions.map((v) {
          final isLast = v == document.versions.last;
          final dateText = v.issueDate != null
              ? 'Expedição: ${DateFormat('dd/MM/yyyy').format(v.issueDate!)}'
              : 'Versão anterior';

          return Column(
            children: [
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.history,
                    color: theme.colorScheme.primary,
                    size: 20,
                  ),
                ),
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        dateText,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (v.isPrincipal)
                      const AppStatusBadge(
                        label: 'Principal',
                        variant: AppBadgeVariant.info,
                      ),
                  ],
                ),
                subtitle: v.attachments.isNotEmpty
                    ? Text(
                        'Ver versão • ${v.attachments.length} ${v.attachments.length == 1 ? "anexo" : "anexos"}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      )
                    : const Text('Ver versão →'),
                trailing: PopupMenuButton<String>(
                  tooltip: 'Ações da versão',
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'principal',
                      child: Text('Definir como principal'),
                    ),
                  ],
                  onSelected: (_) async {
                    final allVersions = [document, ...document.versions];
                    final scaffoldContext = context;
                    final navigator = Navigator.of(context);
                    final success = await viewModel.setAsPrincipal(
                      userId,
                      v,
                      allVersions,
                    );
                    if (!scaffoldContext.mounted) return;
                    if (success) {
                      SnackbarService.showSuccess(
                        scaffoldContext,
                        'Versão definida como principal!',
                      );
                      navigator.pop();
                    } else {
                      SnackbarService.showError(
                        scaffoldContext,
                        viewModel.errorMessage ?? 'Erro.',
                      );
                    }
                  },
                ),
                onTap: () => NavigationUtils.push(
                  context,
                  DocumentDetailScreen(document: v),
                ),
              ),
              if (!isLast)
                Divider(
                  color: theme.colorScheme.outlineVariant.withValues(
                    alpha: 0.5,
                  ),
                  height: 1,
                ),
            ],
          );
        }).toList(),
      ),
    );
  }
}

class _DocumentInfo extends StatelessWidget {
  const _DocumentInfo({required this.label, required this.value, this.action});
  final String label;
  final String value;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: AppSurfaces.panel(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.bodySmall),
                const SizedBox(height: 6),
                SelectableText(value, style: theme.textTheme.bodyLarge),
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}
