import 'package:passfin/core/design_system/widgets/app_list_row.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/core/design_system/borders/app_borders.dart';
import 'package:passfin/core/design_system/colors/app_contrast.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/models/folder_model.dart';

class FolderListTile extends ConsumerWidget {
  final Folder folder;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const FolderListTile({
    super.key,
    required this.folder,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppListRow(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: folder.color != null
                  ? Color(int.parse(folder.color!))
                  : Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: AppBorders.borderRadiusM,
            ),
            child: Icon(
              Icons.folder,
              color: folder.color != null
                  ? AppContrast.foregroundOn(Color(int.parse(folder.color!)))
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              folder.name,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.more_vert),
            tooltip: 'Opções da pasta ${folder.name}',
            onPressed: () {
              showModalBottomSheet(
                context: context,
                builder: (context) => SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        leading: Icon(
                          Icons.delete_outline,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        title: const Text('Excluir Pasta'),
                        subtitle: const Text(
                          'As credenciais voltarão para a tela principal',
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          onDelete();
                        },
                      ),
                    ],
                  ),
                ),
                sheetAnimationStyle: AppAnimations.routeStyle(context),
              );
            },
          ),
        ],
      ),
    );
  }
}
