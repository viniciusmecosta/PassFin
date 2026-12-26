import 'package:passfin/core/design_system/widgets/app_icon_badge.dart';
import 'package:passfin/core/design_system/widgets/app_list_row.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/design_system/widgets/app_sheet.dart';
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
          if (folder.color == null)
            AppIconBadge(Icons.folder, borderRadius: AppBorders.borderRadiusM)
          else
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Color(int.parse(folder.color!)),
                borderRadius: AppBorders.borderRadiusM,
              ),
              child: Icon(
                Icons.folder,
                color: AppContrast.foregroundOn(
                  Color(int.parse(folder.color!)),
                ),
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
              showAppSheet<void>(
                context: context,
                builder: (context) => AppSheet(
                  title: folder.name,
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                    ),
                    leading: Icon(
                      Icons.delete_outline,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    title: const Text('Excluir pasta'),
                    subtitle: const Text(
                      'As credenciais voltarão para a tela principal',
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      onDelete();
                    },
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
