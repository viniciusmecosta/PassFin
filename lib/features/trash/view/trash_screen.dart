import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/core/design_system/widgets/app_card.dart';
import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:passfin/app/widgets/responsive_center.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_feedback_panel.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/documents/viewmodel/document_viewmodel.dart';
import 'package:passfin/features/trash/repository/trash_repository.dart';

class TrashScreen extends ConsumerStatefulWidget {
  const TrashScreen({super.key});

  @override
  ConsumerState<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends ConsumerState<TrashScreen> {
  final _busy = <String>{};

  String _typeName(String collection) => switch (collection) {
    'expenses' => 'Lançamento',
    'credentials' => 'Credencial',
    'documents' => 'Documento',
    'suppliers' => 'Fornecedor',
    _ => 'Item',
  };

  Future<void> _restore(String userId, TrashEntry entry) async {
    setState(() => _busy.add(entry.id));
    try {
      await ref.read(trashRepositoryProvider).restore(userId, entry.id);
      if (mounted) {
        SnackbarService.showSuccess(
          context,
          '${_typeName(entry.collection)} restaurado.',
        );
      }
    } on StateError catch (error) {
      if (mounted) SnackbarService.showError(context, error.message);
    } catch (_) {
      if (mounted) {
        SnackbarService.showError(
          context,
          'Não foi possível restaurar. Tente novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(entry.id));
    }
  }

  Future<void> _deleteForever(String userId, TrashEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir definitivamente?'),
        content: Text('“${entry.title}” não poderá ser restaurado.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
      animationStyle: AppAnimations.routeStyle(context),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy.add(entry.id));
    try {
      await ref.read(trashRepositoryProvider).deleteForever(userId, entry.id);
      if (entry.collection == 'documents') {
        await ref
            .read(documentViewModelProvider)
            .retryPendingAttachmentCleanup(userId);
      }
      if (mounted) {
        SnackbarService.showSuccess(context, 'Item excluído definitivamente.');
      }
    } catch (_) {
      if (mounted) {
        SnackbarService.showError(context, 'Não foi possível excluir o item.');
      }
    } finally {
      if (mounted) setState(() => _busy.remove(entry.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = ref.watch(authViewModelProvider).currentUser?.id;
    final entries = userId == null
        ? null
        : ref.watch(trashEntriesProvider(userId));
    return AppPageScaffold(
      appBar: AppBar(title: const Text('Lixeira')),
      body: userId == null
          ? const AppFeedbackPanel(
              title: 'Entre na sua conta',
              message: 'Faça login para acessar a lixeira.',
            )
          : entries!.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => AppFeedbackPanel(
                title: 'Não foi possível carregar a lixeira',
                message: 'Confira a conexão e tente novamente.',
                type: AppFeedbackType.error,
                actionLabel: 'Tentar novamente',
                onAction: () => ref.invalidate(trashEntriesProvider(userId)),
              ),
              data: (items) => items.isEmpty
                  ? const AppFeedbackPanel(
                      title: 'Lixeira vazia',
                      message: 'Itens excluídos ficam disponíveis por 30 dias.',
                    )
                  : ResponsiveCenter(
                      maxWidth: 760,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        itemCount: items.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) {
                          final entry = items[index];
                          return AppCard(
                            padding: EdgeInsets.zero,
                            child: ListTile(
                              title: Text(entry.title),
                              subtitle: Text(
                                '${_typeName(entry.collection)} · disponível até ${DateFormat('dd/MM/yyyy').format(entry.expiresAt)}',
                              ),
                              trailing: PopupMenuButton<String>(
                                tooltip: 'Ações de ${entry.title}',
                                enabled: !_busy.contains(entry.id),
                                onSelected: (action) {
                                  if (action == 'restore') {
                                    _restore(userId, entry);
                                  } else {
                                    _deleteForever(userId, entry);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                    value: 'restore',
                                    child: Text('Restaurar'),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Excluir definitivamente'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
            ),
    );
  }
}
