import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';

void showDisplayModeSheet(BuildContext context, WidgetRef ref) {
  final authViewModel = ref.read(authViewModelProvider);
  final user = authViewModel.currentUser;
  if (user == null) return;

  const options = <({String value, String title, IconData icon})>[
    (value: 'light', title: 'Claro', icon: Icons.light_mode_outlined),
    (value: 'dark', title: 'Escuro', icon: Icons.dark_mode_outlined),
    (value: 'system', title: 'Sistema', icon: Icons.brightness_auto_outlined),
  ];

  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Modo de exibição',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Escolha como o PassFin usa as cores do aplicativo.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              ...options.map((option) {
                final selected = user.effectiveThemeMode == option.value;
                return ListTile(
                  leading: Icon(option.icon),
                  title: Text(option.title),
                  trailing: selected
                      ? Icon(
                          Icons.check_rounded,
                          color: theme.colorScheme.primary,
                        )
                      : null,
                  onTap: () async {
                    if (authViewModel.isLoading) return;
                    final result = await authViewModel.updateUser(
                      name: user.name,
                      themeMode: option.value,
                    );
                    if (!sheetContext.mounted) return;
                    Navigator.of(sheetContext).pop();
                    if (!result.profileUpdated && context.mounted) {
                      SnackbarService.showError(
                        context,
                        result.errorMessage ??
                            'Não foi possível alterar o modo de exibição.',
                      );
                    }
                  },
                );
              }),
            ],
          ),
        ),
      );
    },
    sheetAnimationStyle: AppAnimations.routeStyle(context),
  );
}
