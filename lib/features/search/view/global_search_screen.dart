import 'package:passfin/core/design_system/widgets/app_icon_badge.dart';
import 'package:passfin/core/design_system/widgets/app_list_row.dart';
import 'package:passfin/app/utils/navigation_utils.dart';
import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/widgets/responsive_center.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_feedback_panel.dart';
import 'package:passfin/core/design_system/widgets/app_skeleton_tile.dart';
import 'package:passfin/core/models/credential_model.dart';
import 'package:passfin/core/models/document_model.dart';
import 'package:passfin/core/models/expense_model.dart';
import 'package:passfin/core/models/supplier_model.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/credentials/view/credential_detail_screen.dart';
import 'package:passfin/features/credentials/viewmodel/credential_viewmodel.dart';
import 'package:passfin/features/documents/view/document_detail_screen.dart';
import 'package:passfin/features/documents/viewmodel/document_viewmodel.dart';
import 'package:passfin/features/expenses/view/expense_detail_screen.dart';
import 'package:passfin/features/expenses/viewmodel/expense_viewmodel.dart';
import 'package:passfin/features/search/domain/global_search_index.dart';
import 'package:passfin/features/search/repository/search_favorites_repository.dart';
import 'package:passfin/features/suppliers/view/supplier_detail_screen.dart';
import 'package:passfin/features/suppliers/viewmodel/supplier_viewmodel.dart';

class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends ConsumerState<GlobalSearchScreen> {
  final _searchController = TextEditingController();
  bool _onlyFavorites = false;
  String? _boundUserId;
  bool _bindingScheduled = false;

  void _bindSources(String userId) {
    if (_boundUserId == userId || _bindingScheduled) return;
    _bindingScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bindingScheduled = false;
      if (!mounted ||
          ref.read(authViewModelProvider).currentUser?.id != userId) {
        return;
      }
      ref.read(expenseViewModelProvider).listenToExpenses(userId);
      ref.read(credentialViewModelProvider).listenToCredentials(userId);
      ref.read(documentViewModelProvider).listenToDocuments(userId);
      final user = ref.read(authViewModelProvider).currentUser;
      if (user?.enableSuppliers == true &&
          !(user?.hiddenNavigationDestinations.contains('suppliers') ??
              false)) {
        ref.read(supplierViewModelProvider).listenToSuppliers(userId);
      }
      setState(() => _boundUserId = userId);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _open(GlobalSearchResult result) {
    final page = switch (result.kind) {
      GlobalSearchKind.expense => ExpenseDetailScreen(
        expense: result.item as Expense,
      ),
      GlobalSearchKind.credential => CredentialDetailScreen(
        credential: result.item as Credential,
      ),
      GlobalSearchKind.document => DocumentDetailScreen(
        document: result.item as Document,
      ),
      GlobalSearchKind.supplier => SupplierDetailScreen(
        supplier: result.item as Supplier,
      ),
    };
    NavigationUtils.push<void>(context, page);
  }

  Future<void> _toggleFavorite(
    String userId,
    GlobalSearchResult result,
    bool favorite,
  ) async {
    try {
      await ref
          .read(searchFavoritesRepositoryProvider)
          .setFavorite(userId, result.favoriteId, !favorite);
    } catch (_) {
      if (mounted) {
        SnackbarService.showError(
          context,
          'Não foi possível atualizar o favorito.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final (userId, hidesDocuments, hidesSuppliers, enableSuppliers) = ref.watch(
      authViewModelProvider.select((v) {
        final user = v.currentUser;
        final hidden = user?.hiddenNavigationDestinations ?? const <String>[];
        return (
          user?.id,
          hidden.contains('documents'),
          hidden.contains('suppliers'),
          user?.enableSuppliers == true,
        );
      }),
    );
    if (userId != null) _bindSources(userId);
    final favorites = userId == null
        ? null
        : ref.watch(searchFavoritesProvider(userId));
    final expenses = ref.watch(expenseViewModelProvider);
    final credentials = ref.watch(credentialViewModelProvider);
    final documents = ref.watch(documentViewModelProvider);
    final suppliers = ref.watch(supplierViewModelProvider);
    final query = _searchController.text.trim();
    final results = userId != null && userId == _boundUserId
        ? GlobalSearchIndex.search(
            query: query,
            expenses: expenses.allExpenses,
            credentials: credentials.allCredentials,
            documents: documents.allDocuments,
            suppliers: suppliers.allSuppliers,
            includeDocuments: !hidesDocuments,
            includeSuppliers: enableSuppliers && !hidesSuppliers,
          )
        : <GlobalSearchResult>[];
    final favoriteIds = favorites?.value ?? const <String>{};
    final visible = results
        .where((result) {
          if (query.isEmpty || _onlyFavorites) {
            return favoriteIds.contains(result.favoriteId);
          }
          return true;
        })
        .take(100)
        .toList();
    final loading =
        userId != _boundUserId ||
        favorites?.isLoading == true && !favorites!.hasValue ||
        visible.isEmpty &&
            (expenses.isLoading ||
                credentials.isLoading ||
                documents.isLoading ||
                suppliers.isLoading);

    return AppPageScaffold(
      appBar: AppBar(title: const Text('Buscar no aplicativo')),
      body: ResponsiveCenter(
        maxWidth: 760,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            children: [
              TextField(
                controller: _searchController,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Buscar lançamentos, credenciais e mais',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Limpar busca',
                          onPressed: () => setState(_searchController.clear),
                          icon: const Icon(Icons.close),
                        ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: FilterChip(
                  label: const Text('Somente favoritos'),
                  selected: _onlyFavorites,
                  onSelected: (value) => setState(() => _onlyFavorites = value),
                ),
              ),
              Expanded(
                child: userId == null
                    ? const AppFeedbackPanel(
                        title: 'Entre na sua conta',
                        message: 'Faça login para buscar seus dados.',
                      )
                    : favorites?.hasError == true &&
                          (query.isEmpty || _onlyFavorites)
                    ? AppFeedbackPanel(
                        title: 'Não foi possível carregar os favoritos',
                        message: 'Confira a conexão e tente novamente.',
                        type: AppFeedbackType.error,
                        actionLabel: 'Tentar novamente',
                        onAction: () =>
                            ref.invalidate(searchFavoritesProvider(userId)),
                      )
                    : loading
                    ? ListView(
                        children: const [
                          AppSkeletonTile(),
                          AppSkeletonTile(),
                          AppSkeletonTile(),
                        ],
                      )
                    : visible.isEmpty
                    ? AppFeedbackPanel(
                        icon: query.isEmpty
                            ? Icons.star_border
                            : Icons.search_off,
                        title: query.isEmpty
                            ? 'Nenhum favorito'
                            : 'Nada encontrado',
                        message: query.isEmpty
                            ? 'Pesquise e toque na estrela para guardar um acesso rápido.'
                            : 'Tente outro nome ou descrição.',
                      )
                    : ListView.separated(
                        itemCount: visible.length,
                        separatorBuilder: (_, _) => const SizedBox.shrink(),
                        itemBuilder: (context, index) {
                          final result = visible[index];
                          final isFavorite = favoriteIds.contains(
                            result.favoriteId,
                          );
                          return AppListRow(
                            padding: EdgeInsets.zero,
                            child: ListTile(
                              leading: AppIconBadge(switch (result.kind) {
                                GlobalSearchKind.expense =>
                                  Icons.receipt_long_outlined,
                                GlobalSearchKind.credential =>
                                  Icons.key_outlined,
                                GlobalSearchKind.document =>
                                  Icons.description_outlined,
                                GlobalSearchKind.supplier =>
                                  Icons.storefront_outlined,
                              }, size: 40),
                              title: Text(
                                result.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                result.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: IconButton(
                                tooltip: isFavorite
                                    ? 'Remover dos favoritos'
                                    : 'Adicionar aos favoritos',
                                icon: Icon(
                                  isFavorite ? Icons.star : Icons.star_border,
                                ),
                                onPressed: () =>
                                    _toggleFavorite(userId, result, isFavorite),
                              ),
                              onTap: () => _open(result),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
