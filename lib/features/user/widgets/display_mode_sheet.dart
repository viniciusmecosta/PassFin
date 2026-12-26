import 'package:passfin/core/design_system/widgets/app_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  showAppSheet<void>(
    context: context,
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      return AppSheet(
        title: 'Modo de exibição',
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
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
      );
    },
  );
}
