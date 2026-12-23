import 'package:passfin/features/user/widgets/vault_settings_tile.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/app/utils/navigation_utils.dart';
import 'package:passfin/app/widgets/responsive_center.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/passfin_brand.dart';
import 'package:passfin/core/design_system/widgets/app_card.dart';
import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/category/view/categories_screen.dart';
import 'package:passfin/features/dashboard/repository/dashboard_layout_repository.dart';
import 'package:passfin/features/dashboard/widgets/dashboard_layout_editor.dart';
import 'package:passfin/features/goals/view/savings_goals_screen.dart';
import 'package:passfin/features/search/view/global_search_screen.dart';
import 'package:passfin/features/trash/view/trash_screen.dart';
import 'package:passfin/features/user/view/account_center_screen.dart';
import 'package:passfin/features/user/view/backup_restore_screen.dart';
import 'package:passfin/features/user/view/drive_connection_screen.dart';
import 'package:passfin/features/user/view/edit_user_screen.dart';
import 'package:passfin/features/user/view/navigation_customization_screen.dart';

import '../widgets/display_mode_sheet.dart';
import '../widgets/drive_csv_export_sheet.dart';
import '../widgets/profile_header.dart';
import '../widgets/settings_tile.dart';
import '../widgets/theme_color_sheet.dart';
import 'home_widgets_screen.dart';

class UserScreen extends ConsumerWidget {
  const UserScreen({super.key});

  Future<void> _updatePreference(
    BuildContext context,
    Future<UpdateUserResult> update,
  ) async {
    final result = await update;
    if (!context.mounted || result.profileUpdated) return;
    SnackbarService.showError(
      context,
      result.errorMessage ??
          'Não foi possível salvar a preferência. Tente novamente.',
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
                  ProfileHeader(user: user),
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
                      onTap: () => showThemeColorSheet(context, ref),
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
                      onTap: () => showDisplayModeSheet(context, ref),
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
                          await _updatePreference(
                            context,
                            authViewModel.updateUser(
                              name: user.name,
                              enableIncomes: value,
                            ),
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
                          await _updatePreference(
                            context,
                            authViewModel.updateUser(
                              name: user.name,
                              enableSuppliers: value,
                            ),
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
                          await _updatePreference(
                            context,
                            authViewModel.updateUser(
                              name: user.name,
                              appLocked: value,
                            ),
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
                          await _updatePreference(
                            context,
                            authViewModel.updateUser(
                              name: user.name,
                              protectScreenCapture: value,
                            ),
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
                      onTap: () => showDriveCsvExportSheet(context),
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
                                onPressed: () async {
                                  final navigator = Navigator.of(context)
                                    ..pop();
                                  await ref
                                      .read(authViewModelProvider)
                                      .logout(context, ref);
                                  navigator.popUntil((route) => route.isFirst);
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
