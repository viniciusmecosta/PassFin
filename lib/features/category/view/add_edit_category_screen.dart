import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/core/models/expense_category_model.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/category/viewmodel/category_viewmodel.dart';

import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/design_system/widgets/app_color_choice.dart';
import 'package:passfin/core/design_system/widgets/app_discard_dialog.dart';
import 'package:passfin/core/design_system/widgets/app_form_page_body.dart';
import 'package:passfin/core/services/pending_write.dart';

import '../widgets/category_form.dart';

class AddEditCategoryScreen extends ConsumerStatefulWidget {
  final ExpenseCategory? category;

  const AddEditCategoryScreen({super.key, this.category});

  @override
  ConsumerState<AddEditCategoryScreen> createState() =>
      _AddEditCategoryScreenState();
}

class _AddEditCategoryScreenState extends ConsumerState<AddEditCategoryScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  IconData? _selectedIcon;
  Color? _selectedColor;
  bool _isSaving = false;
  bool _hasUnsavedChanges = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.category?.name);
    _selectedIcon = widget.category?.icon ?? Icons.category;
    _selectedColor =
        widget.category?.color ?? Color(AppColorChoice.palette.keys.first);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _deleteCategory() async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Arquivar categoria?'),
        content: const Text(
          'A categoria deixará de aparecer nos novos lançamentos. Despesas antigas e orçamento continuam vinculados a ela.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Arquivar'),
          ),
        ],
      ),
      animationStyle: AppAnimations.routeStyle(context),
    );
    if (shouldDelete != true || !mounted) return;

    HapticFeedback.mediumImpact();
    setState(() => _isSaving = true);
    final viewModel = ref.read(categoryViewModelProvider);
    final userId = ref.read(authViewModelProvider).currentUser!.id;
    final scaffoldContext = context;
    final navigator = Navigator.of(context);

    try {
      if (!await confirmOrQueue(
        viewModel.deleteCategory(userId, widget.category!.id!),
      )) {
        unawaited(viewModel.fetchCategories(userId));
      }
      if (scaffoldContext.mounted) {
        SnackbarService.showUndoSnackbar(
          scaffoldContext,
          message: 'Categoria arquivada.',
          onUndo: () async {
            try {
              await viewModel.restoreCategory(userId, widget.category!);
            } catch (_) {
              if (navigator.mounted) {
                SnackbarService.showError(
                  navigator.context,
                  'Não foi possível desfazer o arquivamento.',
                );
              }
            }
          },
        );
        navigator.pop();
      }
    } catch (_) {
      if (scaffoldContext.mounted) {
        SnackbarService.showError(
          scaffoldContext,
          'Não foi possível arquivar a categoria. Tente novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();

    final viewModel = ref.read(categoryViewModelProvider);
    final userId = ref.read(authViewModelProvider).currentUser!.id;
    final navigator = Navigator.of(context);

    final category = ExpenseCategory(
      id: widget.category?.id,
      name: _nameController.text.trim(),
      iconCodePoint: _selectedIcon!.codePoint,
      colorValue: _selectedColor!.toARGB32(),
    );

    try {
      final saved = await confirmOrQueue(
        widget.category == null
            ? viewModel.addCategory(userId, category)
            : viewModel.updateCategory(userId, category),
      );
      if (!saved) unawaited(viewModel.fetchCategories(userId));
      if (!mounted) return;
      if (!saved) {
        SnackbarService.showInfo(
          context,
          'Salvo neste aparelho. Será sincronizado quando houver conexão.',
        );
      }
      _hasUnsavedChanges = false;
      navigator.pop();
    } catch (_) {
      if (mounted) {
        SnackbarService.showError(
          context,
          'Não foi possível salvar a categoria. Tente novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSaving && !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || _isSaving) return;
        if (await confirmDiscardChanges(context) && context.mounted) {
          Navigator.of(context).pop(result);
        }
      },
      child: AppPageScaffold(
        maxContentWidth: 760,
        appBar: AppBar(
          title: Text(
            widget.category == null ? 'Nova Categoria' : 'Editar Categoria',
          ),
          actions: [
            if (widget.category != null)
              IconButton(
                icon: const Icon(Icons.archive_outlined),
                tooltip: 'Arquivar categoria',
                onPressed: _isSaving ? null : _deleteCategory,
              ),
          ],
        ),
        body: AppAnimations.fadeInFromBottom(
          AppFormPageBody(
            form: CategoryForm(
              formKey: _formKey,
              nameController: _nameController,
              selectedIcon: _selectedIcon,
              selectedColor: _selectedColor,
              onChanged: () {
                if (!_hasUnsavedChanges) {
                  setState(() => _hasUnsavedChanges = true);
                }
              },
              onIconChanged: (icon) {
                setState(() {
                  _selectedIcon = icon;
                  _hasUnsavedChanges = true;
                });
              },
              onColorChanged: (color) {
                setState(() {
                  _selectedColor = color;
                  _hasUnsavedChanges = true;
                });
              },
            ),
            action: AppButton(
              label: 'Salvar Categoria',
              onPressed: _submit,
              isLoading: _isSaving,
              icon: Icons.check,
            ),
          ),

          context: context,
        ),
      ),
    );
  }
}
