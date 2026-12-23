import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/core/design_system/borders/app_borders.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_color_choice.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/credentials/viewmodel/credential_viewmodel.dart';

class CreateFolderDialog extends ConsumerStatefulWidget {
  final String userId;

  const CreateFolderDialog({super.key, required this.userId});

  @override
  ConsumerState<CreateFolderDialog> createState() => _CreateFolderDialogState();
}

class _CreateFolderDialogState extends ConsumerState<CreateFolderDialog> {
  final _controller = TextEditingController();
  int _color = 0xFF3B82F6;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = _controller.text.trim();
    if (_saving || name.isEmpty) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(credentialViewModelProvider)
          .createFolder(widget.userId, name, color: _color.toString());
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        SnackbarService.showError(
          context,
          'Não foi possível criar a pasta. Tente novamente.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      scrollable: true,
      shape: RoundedRectangleBorder(borderRadius: AppBorders.borderRadiusXL),
      title: Row(
        children: [
          Icon(
            Icons.create_new_folder_outlined,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: AppSpacing.sm),
          const Flexible(
            child: Text(
              'Nova Pasta',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _controller,
            decoration: InputDecoration(
              labelText: 'Nome da Pasta',
              hintText: 'Ex: Bancos, Social',
              prefixIcon: const Icon(Icons.folder_outlined),
              filled: true,
              fillColor: theme.colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.3,
              ),
              border: OutlineInputBorder(
                borderRadius: AppBorders.borderRadiusM,
                borderSide: BorderSide.none,
              ),
            ),
            textCapitalization: TextCapitalization.sentences,
            autofocus: true,
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Cor de Destaque',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: AppColorChoice.palette.entries
                .map(
                  (entry) => AppColorChoice(
                    color: Color(entry.key),
                    label: 'Cor ${entry.value} da pasta',
                    selected: _color == entry.key,
                    onPressed: () => setState(() => _color = entry.key),
                  ),
                )
                .toList(),
          ),
        ],
      ),
      actionsPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            foregroundColor: theme.colorScheme.onSurfaceVariant,
          ),
          child: const Text(
            'Cancelar',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        FilledButton(
          onPressed: _saving ? null : _create,
          style: FilledButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text(
            'Criar Pasta',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}
