import 'package:passfin/features/user/widgets/vault_settings_tile.dart';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/config/app_theme.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/app/utils/navigation_utils.dart';
import 'package:passfin/app/widgets/responsive_center.dart';
import 'package:passfin/core/design_system/borders/app_borders.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/design_system/widgets/passfin_brand.dart';
import 'package:passfin/core/design_system/widgets/app_card.dart';
import 'package:passfin/core/design_system/widgets/app_color_choice.dart';
import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:passfin/core/services/csv_service.dart';
import 'package:passfin/core/services/drive_service.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/category/view/categories_screen.dart';
import 'package:passfin/features/category/viewmodel/category_viewmodel.dart';
import 'package:passfin/features/credentials/viewmodel/credential_viewmodel.dart';
import 'package:passfin/features/dashboard/repository/dashboard_layout_repository.dart';
import 'package:passfin/features/dashboard/widgets/dashboard_layout_editor.dart';
import 'package:passfin/features/expenses/repository/expense_repository.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';
import 'package:passfin/features/goals/view/savings_goals_screen.dart';
import 'package:passfin/features/search/view/global_search_screen.dart';
import 'package:passfin/features/trash/view/trash_screen.dart';
import 'package:passfin/features/user/view/account_center_screen.dart';
import 'package:passfin/features/user/view/backup_restore_screen.dart';
import 'package:passfin/features/user/view/drive_connection_screen.dart';
import 'package:passfin/features/user/view/edit_user_screen.dart';
import 'package:passfin/features/user/view/navigation_customization_screen.dart';
import 'package:path_provider/path_provider.dart';

import '../widgets/settings_tile.dart';
import 'home_widgets_screen.dart';

class ThemeColorOption {
  final String name;
  final int colorValue;

  const ThemeColorOption(this.name, this.colorValue);
}

const List<ThemeColorOption> _themeColors = [
  ThemeColorOption('Violeta', 0xFF7C3AED),
  ThemeColorOption('Rosa', 0xFFBE185D),
  ThemeColorOption('Âmbar', 0xFFB45309),
  ThemeColorOption('Grafite', 0xFF475569),
  ThemeColorOption('Marrom', 0xFF795548),
  ThemeColorOption('Azul vidro', 0xFF0058D9),
  ThemeColorOption('Azul', 0xFF2563EB),
  ThemeColorOption('Verde', 0xFF15803D),
  ThemeColorOption('Vermelho', 0xFFB91C1C),
  ThemeColorOption('Laranja', 0xFFC2410C),
  ThemeColorOption('Ciano', 0xFF0E7490),
  ThemeColorOption('Índigo', 0xFF4338CA),
  ThemeColorOption('Teal', 0xFF0F766E),
  ThemeColorOption('Vinho', 0xFF9F1239),
];

class UserScreen extends ConsumerWidget {
  const UserScreen({super.key});

  Future<void> _performBackup(
    BuildContext context,
    WidgetRef ref,
    bool exp,
    bool rec,
    bool cred,
    bool cat,
  ) async {
    try {
      final driveService = DriveService();
      final csvService = CsvService();

      final expVm = ref.read(expenseViewModelProvider);
      final credVm = ref.read(credentialViewModelProvider);
      final catVm = ref.read(categoryViewModelProvider);

      final dir = await getTemporaryDirectory();

      int successCount = 0;

      if (exp) {
        final userId = ref.read(authViewModelProvider).currentUser?.id;
        if (userId == null) {
          throw StateError('Entre na sua conta para exportar os lançamentos.');
        }
        final expenses = await ref
            .read(expenseRepositoryProvider)
            .getAllPaged(userId, requireServer: true);
        final csvStr = csvService.generateExpensesCsvString(expenses);
        final file = File('${dir.path}/despesas_backup.csv');
        await file.writeAsBytes(utf8.encode(csvStr));
        final res = await driveService.uploadFile(
          file,
          (p0, p1) {},
          isBackup: true,
        );
        if (res != null) successCount++;
      }

      if (rec) {
        final csvStr = csvService.generateRecurringExpensesCsvString(
          expVm.recurringExpenses,
        );
        final file = File('${dir.path}/despesas_recorrentes_backup.csv');
        await file.writeAsBytes(utf8.encode(csvStr));
        final res = await driveService.uploadFile(
          file,
          (p0, p1) {},
          isBackup: true,
        );
        if (res != null) successCount++;
      }

      if (cred) {
        final csvStr = csvService.generateCredentialsCsvString(
          credVm.allCredentials,
          (credential) => credVm.decryptPassword(
            credential.encryptedPassword,
            recordId: credential.id,
          ),
        );
        final file = File('${dir.path}/credenciais_backup.csv');
        await file.writeAsBytes(utf8.encode(csvStr));
        final res = await driveService.uploadFile(
          file,
          (p0, p1) {},
          isBackup: true,
        );
        if (res != null) successCount++;
      }

      if (cat) {
        final csvStr = csvService.generateCategoriesCsvString(catVm.categories);
        final file = File('${dir.path}/categorias_backup.csv');
        await file.writeAsBytes(utf8.encode(csvStr));
        final res = await driveService.uploadFile(
          file,
          (p0, p1) {},
          isBackup: true,
        );
        if (res != null) successCount++;
      }

      if (context.mounted) {
        if (successCount > 0) {
          SnackbarService.showSuccess(
            context,
            'Backup de $successCount arquivo(s) concluído na pasta Backup do Drive!',
          );
        } else {
          SnackbarService.showError(
            context,
            'Nenhum arquivo foi salvo. Verifique sua conexão.',
          );
        }
      }
    } on DriveAuthorizationCancelled {
      return;
    } catch (e) {
      if (context.mounted) {
        SnackbarService.showError(
          context,
          'Não foi possível concluir o backup. Tente novamente.',
        );
      }
    }
  }

  void _showBackupDialog(BuildContext context, WidgetRef ref) {
    bool backupExpenses = true;
    bool backupRecurring = true;
    bool backupCredentials = true;
    bool backupCategories = true;
    bool isBackingUp = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: AppBorders.borderRadiusVerticalXL,
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 24.0,
                vertical: 16.0,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 24),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Text(
                    'Backup no Google Drive',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Selecione os dados que deseja exportar em formato CSV diretamente para o seu Drive.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 24),
                  CheckboxListTile(
                    title: const Text(
                      'Despesas',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    value: backupExpenses,
                    activeColor: Theme.of(context).colorScheme.primary,
                    onChanged: isBackingUp
                        ? null
                        : (v) => setState(() => backupExpenses = v ?? true),
                  ),
                  CheckboxListTile(
                    title: const Text(
                      'Despesas Recorrentes',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    value: backupRecurring,
                    activeColor: Theme.of(context).colorScheme.primary,
                    onChanged: isBackingUp
                        ? null
                        : (v) => setState(() => backupRecurring = v ?? true),
                  ),
                  CheckboxListTile(
                    title: const Text(
                      'Credenciais',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    value: backupCredentials,
                    activeColor: Theme.of(context).colorScheme.primary,
                    onChanged: isBackingUp
                        ? null
                        : (v) => setState(() => backupCredentials = v ?? true),
                  ),
                  CheckboxListTile(
                    title: const Text(
                      'Categorias',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    value: backupCategories,
                    activeColor: Theme.of(context).colorScheme.primary,
                    onChanged: isBackingUp
                        ? null
                        : (v) => setState(() => backupCategories = v ?? true),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: AppButton(
                      onPressed:
                          isBackingUp ||
                              (!backupExpenses &&
                                  !backupRecurring &&
                                  !backupCredentials &&
                                  !backupCategories)
                          ? () {}
                          : () async {
                              setState(() => isBackingUp = true);
                              await _performBackup(
                                context,
                                ref,
                                backupExpenses,
                                backupRecurring,
                                backupCredentials,
                                backupCategories,
                              );
                              if (context.mounted) Navigator.pop(context);
                            },
                      isLoading: isBackingUp,
                      label: 'Iniciar Backup',
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      sheetAnimationStyle: AppAnimations.routeStyle(context),
    );
  }

  Future<void> _showThemeColorDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final authViewModel = ref.read(authViewModelProvider);
    final user = authViewModel.currentUser;
    final currentThemeColor = user?.themeColor ?? 0xFF0058D9;

    final selected = await showModalBottomSheet<int>(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: AppBorders.borderRadiusVerticalXL,
      ),
      builder: (ctx) {
        final sheetTheme = Theme.of(ctx);
        final isDark = sheetTheme.brightness == Brightness.dark;
        return SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 24.0,
                vertical: 16.0,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 24),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Text(
                    'Cor do Tema',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    alignment: WrapAlignment.center,
                    children: _themeColors.map((colorOption) {
                      final isSelected =
                          colorOption.colorValue == currentThemeColor;
                      final previewColor =
                          user?.themeColor == null && isSelected
                          ? sheetTheme.colorScheme.primary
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
                            const SizedBox(height: 8),
                            Text(
                              colorOption.name,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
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
                  const SizedBox(height: 24),
                ],
              ),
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

  void _showDisplayModeSheet(BuildContext context, WidgetRef ref) {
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
      shape: RoundedRectangleBorder(
        borderRadius: AppBorders.borderRadiusVerticalXL,
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(sheetContext).colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Modo de exibição',
                  style: Theme.of(
                    sheetContext,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Escolha como o PassFin usa as cores do aplicativo.',
                  textAlign: TextAlign.center,
                  style: Theme.of(sheetContext).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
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
                            color: Theme.of(sheetContext).colorScheme.primary,
                          )
                        : null,
                    onTap: () async {
                      final result = await authViewModel.updateUser(
                        name: user.name,
                        themeMode: option.value,
                      );
                      if (sheetContext.mounted && result.profileUpdated) {
                        Navigator.of(sheetContext).pop();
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

  void _showDashboardLayoutEditor(
    BuildContext context,
    String userId,
    DashboardLayout layout,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => DashboardLayoutEditor(userId: userId, initial: layout),
      sheetAnimationStyle: AppAnimations.routeStyle(context),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return AppPageScaffold(
      appBar: AppBar(title: const Text('Meu perfil')),
      body: SafeArea(
        child: Consumer(
          builder: (context, ref, _) {
            final authViewModel = ref.watch(authViewModelProvider);
            final user = authViewModel.currentUser;
            final layoutState = user == null
                ? null
                : ref.watch(dashboardLayoutProvider(user.id));
            final dashboardLayout = layoutState?.asData?.value;
            final avatarPath = user?.avatarPath;
            ImageProvider? imageProvider;

            String? formattedPhone = user?.phoneNumber;
            if (formattedPhone != null && formattedPhone.isNotEmpty) {
              final digits = formattedPhone.replaceAll(RegExp(r'\D'), '');
              if (digits.length == 11) {
                formattedPhone =
                    '(${digits.substring(0, 2)}) ${digits.substring(2, 3)}.${digits.substring(3, 7)}.${digits.substring(7, 11)}';
              } else if (digits.length == 10) {
                formattedPhone =
                    '(${digits.substring(0, 2)}) ${digits.substring(2, 6)}.${digits.substring(6, 10)}';
              }
            }

            if (avatarPath != null && avatarPath.isNotEmpty) {
              if (Uri.tryParse(avatarPath)?.isAbsolute == true) {
                imageProvider = NetworkImage(avatarPath);
              } else {
                try {
                  imageProvider = MemoryImage(base64Decode(avatarPath));
                } catch (e) {
                  imageProvider = null;
                }
              }
            }

            Widget buildSection(String title, List<Widget> children) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 8, bottom: 8, top: 16),
                    child: Text(
                      title.toUpperCase(),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(children: children),
                  ),
                ],
              );
            }

            return ResponsiveCenter(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 36,
                        backgroundColor: theme.colorScheme.primaryContainer,
                        backgroundImage: imageProvider,
                        child: imageProvider == null
                            ? Icon(
                                Icons.person,
                                size: 36,
                                color: theme.colorScheme.onPrimaryContainer,
                              )
                            : null,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.name ?? 'Usuário',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              user?.email ?? '',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            if (formattedPhone != null &&
                                formattedPhone.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  formattedPhone,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  buildSection('Conta', [
                    SettingsTile(
                      icon: Icons.person_outline,
                      title: 'Editar Perfil',
                      subtitle: 'Atualize seu nome, telefone e senha',
                      onTap: () {
                        NavigationUtils.push(context, const EditUserScreen());
                      },
                    ),
                  ]),
                  buildSection('Aparência', [
                    SettingsTile(
                      icon: Icons.palette_outlined,
                      title: 'Cor do Tema',
                      subtitle: 'Personalize a cor principal',
                      onTap: () => _showThemeColorDialog(context, ref),
                    ),
                    const Divider(height: 1, indent: 56, endIndent: 16),
                    SettingsTile(
                      icon: Icons.brightness_auto_outlined,
                      title: 'Modo de exibição',
                      subtitle: 'Escolha claro, escuro ou sistema',
                      trailing: Text(
                        switch (user?.effectiveThemeMode) {
                          'light' => 'Claro',
                          'dark' => 'Escuro',
                          _ => 'Sistema',
                        },
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      onTap: () => _showDisplayModeSheet(context, ref),
                    ),
                    const Divider(height: 1, indent: 56, endIndent: 16),
                    SettingsTile(
                      icon: Icons.dashboard_customize_outlined,
                      title: 'Personalizar painel',
                      subtitle: 'Escolha e ordene cartões e atalhos',
                      onTap: user == null
                          ? null
                          : () {
                              if (dashboardLayout != null) {
                                _showDashboardLayoutEditor(
                                  context,
                                  user.id,
                                  dashboardLayout,
                                );
                              } else if (layoutState?.hasError == true) {
                                ref.invalidate(
                                  dashboardLayoutProvider(user.id),
                                );
                                SnackbarService.showError(
                                  context,
                                  'Não foi possível carregar o painel. Tentando novamente.',
                                );
                              } else {
                                SnackbarService.showInfo(
                                  context,
                                  'Carregando as opções do painel.',
                                );
                              }
                            },
                    ),
                    if (!kIsWeb &&
                        defaultTargetPlatform == TargetPlatform.android) ...[
                      const Divider(height: 1, indent: 56, endIndent: 16),
                      SettingsTile(
                        icon: Icons.widgets_outlined,
                        title: 'Widgets do celular',
                        subtitle: 'Escolha um modelo para a tela inicial',
                        onTap: () => NavigationUtils.push(
                          context,
                          const HomeWidgetsScreen(),
                        ),
                      ),
                    ],
                  ]),
                  buildSection('Recursos', [
                    SettingsTile(
                      icon: Icons.search_outlined,
                      title: 'Busca e favoritos',
                      subtitle: 'Encontre dados e guarde acessos rápidos',
                      onTap: () => NavigationUtils.push(
                        context,
                        const GlobalSearchScreen(),
                      ),
                    ),
                    const Divider(height: 1, indent: 56, endIndent: 16),
                    SettingsTile(
                      icon: Icons.view_week_outlined,
                      title: 'Personalizar abas',
                      subtitle: 'Escolha as seções e a ordem de exibição',
                      onTap: () => NavigationUtils.push(
                        context,
                        const NavigationCustomizationScreen(),
                      ),
                    ),
                    const Divider(height: 1, indent: 56, endIndent: 16),
                    SettingsSwitchTile(
                      icon: Icons.account_balance_wallet_outlined,
                      title: 'Habilitar Receitas',
                      subtitle: 'Exibe entradas e saldo no painel principal',
                      value: user?.enableIncomes ?? false,
                      onChanged: (value) async {
                        if (user != null) {
                          await authViewModel.updateUser(
                            name: user.name,
                            enableIncomes: value,
                          );
                        }
                      },
                    ),
                    const Divider(height: 1, indent: 56, endIndent: 16),
                    SettingsSwitchTile(
                      icon: Icons.storefront_outlined,
                      title: 'Habilitar Fornecedores',
                      subtitle: 'Exibe o módulo de fornecedores',
                      value: user?.enableSuppliers ?? false,
                      onChanged: (value) async {
                        if (user != null) {
                          await authViewModel.updateUser(
                            name: user.name,
                            enableSuppliers: value,
                          );
                        }
                      },
                    ),
                    const Divider(height: 1, indent: 56, endIndent: 16),
                    SettingsTile(
                      icon: Icons.category_outlined,
                      title: 'Gerenciar Categorias',
                      subtitle: 'Personalize categorias de despesas',
                      onTap: () {
                        NavigationUtils.push(context, const CategoriesScreen());
                      },
                    ),
                    const Divider(height: 1, indent: 56, endIndent: 16),
                    SettingsTile(
                      icon: Icons.flag_outlined,
                      title: 'Metas',
                      subtitle: 'Acompanhe objetivos e valores guardados',
                      onTap: () {
                        NavigationUtils.push(
                          context,
                          const SavingsGoalsScreen(),
                        );
                      },
                    ),
                  ]),
                  buildSection('Segurança e privacidade', [
                    const VaultSettingsTile(),
                    SettingsTile(
                      icon: Icons.manage_accounts_outlined,
                      title: 'Conta e recuperação',
                      subtitle: 'Email, verificação e opções de acesso',
                      onTap: () => NavigationUtils.push(
                        context,
                        const AccountCenterScreen(),
                      ),
                    ),
                    const Divider(height: 1, indent: 56, endIndent: 16),
                    SettingsSwitchTile(
                      icon: Icons.lock_outline,
                      title: 'Bloquear ao sair do aplicativo',
                      subtitle:
                          'Exige autenticação biométrica ou PIN ao reabrir',
                      value: user?.appLocked ?? true,
                      onChanged: (value) async {
                        if (user != null) {
                          await authViewModel.updateUser(
                            name: user.name,
                            appLocked: value,
                          );
                        }
                      },
                    ),
                    const Divider(height: 1, indent: 56, endIndent: 16),
                    SettingsSwitchTile(
                      icon: Icons.screen_lock_portrait_outlined,
                      title: 'Proteger captura de tela',
                      subtitle:
                          'Impede gravação e prints de dados confidenciais',
                      value: user?.effectiveProtectScreenCapture ?? true,
                      onChanged: (value) async {
                        if (user != null) {
                          await authViewModel.updateUser(
                            name: user.name,
                            protectScreenCapture: value,
                          );
                        }
                      },
                    ),
                  ]),
                  buildSection('Dados e recuperação', [
                    SettingsTile(
                      icon: Icons.cloud_outlined,
                      title: 'Google Drive',
                      subtitle: 'Conexão para documentos e backups',
                      onTap: () => NavigationUtils.push(
                        context,
                        const DriveConnectionScreen(),
                      ),
                    ),
                    const Divider(height: 1, indent: 56, endIndent: 16),
                    SettingsTile(
                      icon: Icons.delete_outline,
                      title: 'Lixeira',
                      subtitle: 'Restaure itens removidos',
                      onTap: () =>
                          NavigationUtils.push(context, const TrashScreen()),
                    ),
                    const Divider(height: 1, indent: 56, endIndent: 16),
                    SettingsTile(
                      icon: Icons.shield_outlined,
                      title: 'Backup',
                      subtitle: 'Criar, agendar e restaurar cópias',
                      onTap: () {
                        NavigationUtils.push(
                          context,
                          const BackupRestoreScreen(),
                        );
                      },
                    ),
                    const Divider(height: 1, indent: 56, endIndent: 16),
                    SettingsTile(
                      icon: Icons.cloud_upload_outlined,
                      title: 'Exportar planilhas CSV',
                      subtitle: 'Exportação separada do backup criptografado',
                      onTap: () => _showBackupDialog(context, ref),
                    ),
                  ]),
                  buildSection('Sessão', [
                    SettingsTile(
                      icon: Icons.logout,
                      title: 'Sair do Aplicativo',
                      subtitle: 'Encerrar a sessão com segurança',
                      iconColor: theme.colorScheme.error,
                      textColor: theme.colorScheme.error,
                      trailing: const SizedBox.shrink(),
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (_) => AlertDialog(
                            title: Text(
                              "Confirmar Logout",
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            content: Text(
                              "Deseja realmente sair do aplicativo?",
                              style: theme.textTheme.bodyMedium,
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(context).pop(),
                                child: Text(
                                  "Cancelar",
                                  style: theme.textTheme.labelLarge,
                                ),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: theme.colorScheme.error,
                                  foregroundColor: theme.colorScheme.onError,
                                ),
                                onPressed: () {
                                  Navigator.of(context).pop();
                                  ref
                                      .read(authViewModelProvider)
                                      .logout(context, ref);
                                },
                                child: Text(
                                  "Sair",
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: theme.colorScheme.onError,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          animationStyle: AppAnimations.routeStyle(context),
                        );
                      },
                    ),
                  ]),
                  const SizedBox(height: AppSpacing.xl),
                  const Center(child: PassFinBrand(showName: true, width: 148)),
                  const SizedBox(height: AppSpacing.xxl),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
