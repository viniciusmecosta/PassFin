import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/design_system/widgets/app_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_color_choice.dart';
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
  String? _saveError;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = _controller.text.trim();
    if (_saving || name.isEmpty) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await ref
          .read(credentialViewModelProvider)
          .createFolder(widget.userId, name, color: _color.toString());
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = 'Não foi possível criar a pasta. Tente novamente.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: !_saving,
      child: AppSheet(
        title: 'Nova pasta',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _controller,
              decoration: const InputDecoration(
                labelText: 'Nome da pasta',
                hintText: 'Ex: Bancos, Social',
                prefixIcon: Icon(Icons.folder_outlined),
              ),
              textCapitalization: TextCapitalization.sentences,
              autofocus: true,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Cor de destaque',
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
            if (_saveError != null) ...[
              const SizedBox(height: AppSpacing.md),
              Semantics(
                liveRegion: true,
                child: Text(
                  _saveError!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: 'Criar pasta',
              onPressed: _create,
              isLoading: _saving,
              isFullWidth: true,
            ),
            TextButton(
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
          ],
        ),
      ),
    );
  }
}
