import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/theme/app_semantic_colors.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/design_system/widgets/app_card.dart';
import 'package:passfin/core/import_export/import_plan.dart';

class RestorePlanCard extends StatelessWidget {
  final ImportPlan plan;
  final Set<String> revealed;
  final bool legacyReviewed;
  final bool isRestoring;
  final String progressStatus;
  final double progressValue;
  final ValueChanged<ConflictResolution> onResolutionChanged;
  final ValueChanged<String> onToggleReveal;
  final ValueChanged<bool> onLegacyReviewedChanged;
  final VoidCallback onRestore;

  const RestorePlanCard({
    super.key,
    required this.plan,
    required this.revealed,
    required this.legacyReviewed,
    required this.isRestoring,
    required this.progressStatus,
    required this.progressValue,
    required this.onResolutionChanged,
    required this.onToggleReveal,
    required this.onLegacyReviewedChanged,
    required this.onRestore,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = theme.extension<AppSemanticColors>();

    return AppCard(
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  plan.isUidMatched ? Icons.verified_user : Icons.error_outline,
                  color: plan.isUidMatched
                      ? semantic?.onSuccessContainer
                      : theme.colorScheme.error,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    plan.isUidMatched
                        ? 'Conta compatível com o backup'
                        : 'Backup pertence a outra conta (${plan.originUid})',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: plan.isUidMatched
                          ? semantic?.onSuccessContainer
                          : theme.colorScheme.error,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(
                  avatar: Icon(
                    Icons.add_circle,
                    color: semantic?.onSuccessContainer,
                    size: 18,
                  ),
                  label: Text('Criar: ${plan.createCount}'),
                ),
                Chip(
                  avatar: Icon(
                    Icons.check,
                    color: theme.colorScheme.onSurfaceVariant,
                    size: 18,
                  ),
                  label: Text('Idênticos: ${plan.skipCount}'),
                ),
                Chip(
                  avatar: Icon(
                    Icons.warning_amber,
                    color: semantic?.onWarningContainer,
                    size: 18,
                  ),
                  label: Text('Conflitos: ${plan.conflictCount}'),
                ),
                Chip(
                  avatar: const Icon(
                    Icons.attach_file,
                    color: Colors.blue,
                    size: 18,
                  ),
                  label: Text('Anexos: ${plan.attachmentsToUploadCount}'),
                ),
              ],
            ),
            if (plan.conflictCount > 0) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'Política de Resolução de Conflitos:',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.xs),
              SegmentedButton<ConflictResolution>(
                segments: const [
                  ButtonSegment(
                    value: ConflictResolution.keepTarget,
                    label: Text('Manter Atual (Padrão)'),
                    icon: Icon(Icons.shield_outlined),
                  ),
                  ButtonSegment(
                    value: ConflictResolution.replaceWithSource,
                    label: Text('Substituir pelo Backup'),
                    icon: Icon(Icons.file_download),
                  ),
                ],
                selected: {
                  plan.items
                      .firstWhere((i) => i.action == ImportAction.conflict)
                      .resolution,
                },
                onSelectionChanged: (selection) =>
                    onResolutionChanged(selection.first),
              ),
            ],
            if (plan.orphans.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              ExpansionTile(
                title: Text(
                  'Vínculos Órfãos Detectados (${plan.orphans.length})',
                  style: TextStyle(
                    fontSize: 13,
                    color: semantic?.onWarningContainer,
                  ),
                ),
                children: plan.orphans
                    .map(
                      (o) => ListTile(
                        dense: true,
                        title: Text(o, style: const TextStyle(fontSize: 12)),
                      ),
                    )
                    .toList(),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            if (isRestoring) ...[
              LinearProgressIndicator(value: progressValue),
              const SizedBox(height: AppSpacing.xs),
              Text(
                progressStatus,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (plan.requiresLegacyPasswordReview) ...[
              Text(
                'Confira as senhas recuperadas com a chave antiga antes de restaurar.',
                style: theme.textTheme.titleSmall,
              ),
              for (final item in plan.items)
                if (item.collection == 'credentials' &&
                    item.portablePassword != null)
                  ListTile(
                    title: Text(
                      item.sourceData['location']?.toString() ?? 'Credencial',
                    ),
                    subtitle: Text(
                      revealed.contains(item.documentId)
                          ? item.portablePassword!
                          : '••••••••••••',
                    ),
                    trailing: IconButton(
                      tooltip: 'Conferir senha',
                      icon: const Icon(Icons.visibility_outlined),
                      onPressed: () => onToggleReveal(item.documentId),
                    ),
                  ),
              for (final item in plan.items)
                if (item.portablePasswords != null)
                  for (final password in item.portablePasswords!.entries)
                    ListTile(
                      title: Text('Lixeira · ${password.key}'),
                      subtitle: Text(
                        revealed.contains('${item.documentId}/${password.key}')
                            ? password.value
                            : '••••••••••••',
                      ),
                      trailing: IconButton(
                        tooltip: 'Conferir senha',
                        icon: const Icon(Icons.visibility_outlined),
                        onPressed: () => onToggleReveal(
                          '${item.documentId}/${password.key}',
                        ),
                      ),
                    ),
              CheckboxListTile(
                value: legacyReviewed,
                onChanged: (value) => onLegacyReviewedChanged(value ?? false),
                title: const Text(
                  'Conferi as senhas recuperadas com a chave antiga.',
                ),
              ),
            ],
            AppButton(
              label: 'Confirmar e Restaurar Dados',
              icon: Icons.restore,
              isLoading: isRestoring,
              isFullWidth: true,
              onPressed:
                  !plan.canExecute ||
                      isRestoring ||
                      (plan.requiresLegacyPasswordReview && !legacyReviewed)
                  ? null
                  : onRestore,
            ),
          ],
        ),
      ),
    );
  }
}
