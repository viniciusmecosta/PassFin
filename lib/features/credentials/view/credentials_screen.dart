import 'package:passfin/core/design_system/widgets/app_fab.dart';
import 'package:passfin/core/security/vault_session.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/design_system/widgets/app_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/navigation/app_destination.dart';
import 'package:passfin/app/utils/navigation_utils.dart';
import 'package:passfin/app/viewmodel/navigation_viewmodel.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/app/widgets/animated_item_sliver.dart';
import 'package:passfin/app/widgets/responsive_center.dart';
import 'package:passfin/core/design_system/widgets/app_search_field.dart';
import 'package:passfin/core/design_system/widgets/app_feedback_panel.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/models/credential_model.dart';
import 'package:passfin/core/models/folder_model.dart';
import 'package:passfin/core/services/app_lock_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/credentials/view/add_credential_screen.dart';
import 'package:passfin/features/credentials/viewmodel/credential_viewmodel.dart';
import 'package:passfin/features/credentials/widgets/folder_list_tile.dart';

import '../widgets/create_folder_dialog.dart';
import '../widgets/credential_export_sheet.dart';
import '../widgets/credential_list_tile.dart';
import '../widgets/credentials_list_skeleton.dart';

class CredentialsScreen extends ConsumerStatefulWidget {
  const CredentialsScreen({super.key});

  @override
  ConsumerState<CredentialsScreen> createState() => _CredentialsScreenState();
}

class _CredentialsScreenState extends ConsumerState<CredentialsScreen> {
  bool _isSearching = false;
  bool _isProcessing = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authViewModel = ref.read(authViewModelProvider);
      if (authViewModel.currentUser != null) {
        final credentialViewModel = ref.read(credentialViewModelProvider);
        credentialViewModel.listenToCredentials(authViewModel.currentUser!.id);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleRefresh() async {
    final authViewModel = ref.read(authViewModelProvider);
    if (mounted && authViewModel.currentUser != null) {
      ref
          .read(credentialViewModelProvider)
          .retryListenToCredentials(authViewModel.currentUser!.id);
    }
  }

  void _import(BuildContext context) async {
    setState(() => _isProcessing = true);

    final viewModel = ref.read(credentialViewModelProvider);
    final authViewModel = ref.read(authViewModelProvider);
    final appLock = ref.read(appLockServiceProvider);

    appLock.beginExternalPick();
    try {
      await viewModel.importCredentialsFromCsv(
        authViewModel.currentUser!.id,
        context: context,
        onFilePicked: appLock.endExternalPick,
      );
    } finally {
      appLock.endExternalPick();
    }

    if (mounted) setState(() => _isProcessing = false);
  }

  Future<void> _export(BuildContext context, {String type = 'csv'}) async {
    final confirmed = await confirmSensitiveExport(
      context,
      title: 'Exportar credenciais?',
      message: type == 'csv'
          ? 'O arquivo CSV inclui as senhas em texto legível. Compartilhe somente com um destino confiável e apague a cópia quando terminar.'
          : 'O relatório PDF pode incluir dados das suas credenciais. Compartilhe somente com um destino confiável.',
    );
    if (!confirmed || !context.mounted) return;
    setState(() => _isProcessing = true);
    try {
      final viewModel = ref.read(credentialViewModelProvider);
      if (type == 'csv') {
        await viewModel.exportCredentialsToCsv(context);
      } else if (type == 'pdf') {
        await viewModel.exportCredentialsToPdf(context);
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _showCreateFolderDialog(BuildContext context, String userId) {
    showAppSheet<void>(
      context: context,
      isDismissible: false,
      builder: (_) => CreateFolderDialog(userId: userId),
    );
  }

  void _closeSearch() {
    setState(() {
      _isSearching = false;
      _searchController.clear();
    });
    ref.read(credentialViewModelProvider).setSearchQuery('');
  }

  bool _ensureVaultReady() {
    final vault = ref.read(vaultSessionProvider);
    if (vault.status == VaultStatus.idle || vault.isReady) return true;
    SnackbarService.showError(
      context,
      'Conclua a proteção do cofre pelo Perfil antes de criar uma senha.',
    );
    return false;
  }

  void _addCredential() {
    if (_ensureVaultReady()) {
      NavigationUtils.push(context, const AddCredentialScreen());
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(credentialViewModelProvider);
    final vault = ref.watch(vaultSessionProvider);
    final vaultUnavailable = vault.status != VaultStatus.idle && !vault.isReady;
    final theme = Theme.of(context);
    final authVm = ref.read(authViewModelProvider);

    final isActive = ref.watch(
      navigationViewModelProvider.select(
        (v) => v.currentDestination == AppDestination.credentials,
      ),
    );
    final handlesBack = vm.currentFolderId != null || _isSearching;
    ref
        .read(navigationViewModelProvider)
        .setTabHandlesBack(AppDestination.credentials, handlesBack);

    return PopScope(
      canPop: !(isActive && handlesBack),
      onPopInvokedWithResult: (didPop, result) {
        if (didPop || !isActive) return;
        if (_isSearching) {
          _closeSearch();
          return;
        }
        if (vm.currentFolderId != null) {
          vm.exitFolder();
        }
      },
      child: AppPageScaffold(
        appBar: AppBar(
          leading: (_isSearching || vm.currentFolderId != null)
              ? IconButton(
                  icon: const Icon(Icons.arrow_back),
                  tooltip: 'Voltar',
                  onPressed: () {
                    if (_isSearching) {
                      _closeSearch();
                    } else if (vm.currentFolderId != null) {
                      vm.exitFolder();
                    }
                  },
                )
              : null,
          title: AnimatedSwitcher(
            duration: AppAnimations.durationFor(
              context,
              const Duration(milliseconds: 300),
            ),
            transitionBuilder: (child, animation) =>
                FadeTransition(opacity: animation, child: child),
            child: _isSearching
                ? AppSearchField(
                    controller: _searchController,
                    hint: 'Buscar credenciais...',
                    onChanged: vm.setSearchQuery,
                    onClear: () {
                      _searchController.clear();
                      vm.setSearchQuery('');
                    },
                  )
                : Text(
                    vm.currentFolder?.name ?? 'Credenciais',
                    key: const ValueKey('titleText'),
                  ),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(4),
            child: _isProcessing
                ? const LinearProgressIndicator()
                : const SizedBox(height: 4),
          ),
          actions: [
            if (!_isSearching)
              IconButton(
                icon: const Icon(Icons.search),
                tooltip: 'Buscar',
                onPressed: () {
                  setState(() {
                    _isSearching = true;
                  });
                },
              ),
            if (!_isSearching)
              PopupMenuButton(
                tooltip: 'Importar e exportar',
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'import',
                    child: Row(
                      children: [
                        Icon(
                          Icons.upload_file_rounded,
                          size: 18,
                          color: theme.colorScheme.onSurface,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        const Flexible(child: Text('Importar de CSV')),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'export_csv',
                    child: Row(
                      children: [
                        Icon(
                          Icons.grid_on,
                          size: 18,
                          color: theme.colorScheme.onSurface,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        const Flexible(child: Text('Exportar para CSV')),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'export_pdf',
                    child: Row(
                      children: [
                        Icon(
                          Icons.picture_as_pdf,
                          size: 18,
                          color: theme.colorScheme.onSurface,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        const Flexible(child: Text('Exportar para PDF')),
                      ],
                    ),
                  ),
                ],
                onSelected: (value) {
                  if (value == 'import') _import(context);
                  if (value == 'export_csv') _export(context, type: 'csv');
                  if (value == 'export_pdf') _export(context, type: 'pdf');
                },
              ),
          ],
        ),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: _handleRefresh,
            color: theme.colorScheme.primary,
            backgroundColor: theme.colorScheme.surface,
            child: ResponsiveCenter(
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  if (vaultUnavailable)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Row(
                              children: [
                                const Icon(Icons.shield_outlined),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Text(
                                    vault.status == VaultStatus.loading
                                        ? 'Carregando a proteção do cofre…'
                                        : 'Conclua a proteção do cofre na seção Segurança e privacidade do Perfil para acessar suas senhas.',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (vm.isLoading)
                    const CredentialsListSkeleton()
                  else if (vm.loadErrorMessage != null &&
                      vm.currentDisplayItems.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: AppFeedbackPanel(
                        title: 'Falha ao carregar o cofre',
                        message: vm.loadErrorMessage!,
                        type: AppFeedbackType.error,
                        actionLabel: 'Tentar novamente',
                        onAction: () {
                          final user = ref
                              .read(authViewModelProvider)
                              .currentUser;
                          if (user != null) {
                            vm.retryListenToCredentials(user.id);
                          }
                        },
                      ),
                    )
                  else if (vm.currentDisplayItems.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: AppFeedbackPanel(
                        icon: _isSearching || vm.searchQuery.isNotEmpty
                            ? Icons.search_off_outlined
                            : (vm.currentFolderId != null
                                  ? Icons.folder_open_outlined
                                  : Icons.key_off_outlined),
                        title: _isSearching || vm.searchQuery.isNotEmpty
                            ? 'Nenhuma credencial encontrada para a busca'
                            : (vm.currentFolderId != null
                                  ? 'Esta pasta está vazia'
                                  : 'Nenhuma credencial'),
                        message: _isSearching || vm.searchQuery.isNotEmpty
                            ? ''
                            : 'Guarde logins e senhas para consultar quando precisar.',
                        actionLabel: _isSearching || vm.searchQuery.isNotEmpty
                            ? 'Limpar busca'
                            : (vm.currentFolderId != null
                                  ? 'Adicionar credencial'
                                  : 'Nova credencial'),
                        onAction: () {
                          if (_isSearching || vm.searchQuery.isNotEmpty) {
                            _closeSearch();
                          } else {
                            _addCredential();
                          }
                        },
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.lg,
                        AppSpacing.md,
                        96.0,
                      ),
                      sliver: AnimatedItemSliver<dynamic>(
                        items: vm.currentDisplayItems,
                        identity: (item) => item is Folder
                            ? 'folder_${item.id}'
                            : 'credential_${(item as Credential).id}',
                        itemBuilder: (context, item) {
                          if (item is Folder) {
                            return FolderListTile(
                              key: ValueKey('folder_${item.id}'),
                              folder: item,
                              onTap: () => vm.enterFolder(item.id!),
                              onDelete: () => vm.deleteFolder(
                                authVm.currentUser!.id,
                                item.id!,
                              ),
                            );
                          } else if (item is Credential) {
                            return CredentialListTile(
                              key: ValueKey('cred_${item.id}'),
                              credential: item,
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        floatingActionButton: AppFab(
          heroTag: 'fab_credentials',
          onPressed: () {
            if (!_ensureVaultReady()) return;
            if (vm.currentFolderId != null) {
              NavigationUtils.push(context, const AddCredentialScreen());
            } else {
              showAppSheet<void>(
                context: context,
                builder: (ctx) => AppSheet(
                  title: 'Adicionar',
                  padding: EdgeInsets.zero,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                        ),
                        leading: const Icon(Icons.key),
                        title: const Text('Nova credencial'),
                        onTap: () {
                          Navigator.pop(ctx);
                          NavigationUtils.push(
                            context,
                            const AddCredentialScreen(),
                          );
                        },
                      ),
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                        ),
                        leading: const Icon(Icons.create_new_folder),
                        title: const Text('Nova pasta'),
                        onTap: () {
                          Navigator.pop(ctx);
                          _showCreateFolderDialog(
                            context,
                            authVm.currentUser!.id,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              );
            }
          },
          label: "Novo",
        ),
      ),
    );
  }
}
