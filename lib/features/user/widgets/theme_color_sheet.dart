import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/config/app_theme.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_color_choice.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';

const _themeColors = <({String name, int colorValue})>[
  (name: 'Violeta', colorValue: 0xFF7C3AED),
  (name: 'Rosa', colorValue: 0xFFBE185D),
  (name: 'Âmbar', colorValue: 0xFFB45309),
  (name: 'Grafite', colorValue: 0xFF475569),
  (name: 'Marrom', colorValue: 0xFF795548),
  (name: 'Azul vidro', colorValue: 0xFF0058D9),
  (name: 'Azul', colorValue: 0xFF2563EB),
  (name: 'Verde', colorValue: 0xFF15803D),
  (name: 'Vermelho', colorValue: 0xFFB91C1C),
  (name: 'Laranja', colorValue: 0xFFC2410C),
  (name: 'Ciano', colorValue: 0xFF0E7490),
  (name: 'Índigo', colorValue: 0xFF4338CA),
  (name: 'Teal', colorValue: 0xFF0F766E),
  (name: 'Vinho', colorValue: 0xFF9F1239),
];

Future<void> showThemeColorSheet(BuildContext context, WidgetRef ref) async {
  final authViewModel = ref.read(authViewModelProvider);
  final user = authViewModel.currentUser;
  final currentThemeColor = user?.themeColor ?? 0xFF0058D9;

  final selected = await showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final isDark = theme.brightness == Brightness.dark;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Cor do Tema',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.md,
                alignment: WrapAlignment.center,
                children: _themeColors.map((colorOption) {
                  final isSelected =
                      colorOption.colorValue == currentThemeColor;
                  final previewColor = user?.themeColor == null && isSelected
                      ? theme.colorScheme.primary
                      : AppTheme.effectivePrimary(
                          isDark: isDark,
                          colorValue: colorOption.colorValue,
                        );
                  return SizedBox(
                    width: 92,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppColorChoice(
                          color: previewColor,
                          label: 'Escolher cor ${colorOption.name} do tema',
                          selected: isSelected,
                          diameter: 50,
                          onPressed: () =>
                              Navigator.pop(ctx, colorOption.colorValue),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          colorOption.name,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      );
    },
    sheetAnimationStyle: AppAnimations.routeStyle(context),
  );
  if (selected == null ||
      selected == currentThemeColor ||
      !context.mounted ||
      user == null ||
      ref.read(authViewModelProvider).currentUser?.id != user.id) {
    return;
  }
  final result = await authViewModel.updateUser(
    name: user.name,
    themeColor: selected,
  );
  if (!context.mounted) return;
  if (!result.profileUpdated) {
    SnackbarService.showError(
      context,
      result.errorMessage ??
          'Não foi possível atualizar a cor do tema. Tente novamente.',
    );
  }
}
