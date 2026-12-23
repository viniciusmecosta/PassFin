import 'package:auto_size_text/auto_size_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/utils/navigation_utils.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_card.dart';
import 'package:passfin/core/design_system/widgets/app_status_badge.dart';
import 'package:passfin/core/models/document_model.dart';
import 'package:passfin/features/documents/view/document_detail_screen.dart';

class DocumentListTile extends ConsumerWidget {
  const DocumentListTile({super.key, required this.doc});

  final Document doc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 17;
    const principalBadge = AppStatusBadge(
      label: 'Principal',
      variant: AppBadgeVariant.info,
    );

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: () {
        NavigationUtils.push(context, DocumentDetailScreen(document: doc));
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: theme.colorScheme.primary.withAlpha(
              (255 * 0.1).round(),
            ),
            child: Icon(
              Icons.description_outlined,
              color: theme.colorScheme.primary,
              size: 24,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: AutoSizeText(
                        doc.documentName,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface,
                        ),
                        maxLines: 1,
                        minFontSize: 14,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (doc.isPrincipal && !largeText) ...[
                      const SizedBox(width: AppSpacing.xs),
                      principalBadge,
                    ],
                  ],
                ),
                if (doc.isPrincipal && largeText) principalBadge,
                if (doc.number != null && doc.number!.trim().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Nº: ${doc.number!}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Icon(
            Icons.chevron_right_rounded,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}
