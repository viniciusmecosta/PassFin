import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/design_system/widgets/app_discard_dialog.dart';
import 'package:passfin/core/design_system/widgets/app_form_page_body.dart';
import 'package:passfin/core/services/pending_write.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/suppliers/viewmodel/supplier_viewmodel.dart';

import '../widgets/supplier_form.dart';

class AddSupplierScreen extends ConsumerStatefulWidget {
  const AddSupplierScreen({super.key});

  @override
  ConsumerState<AddSupplierScreen> createState() => _AddSupplierScreenState();
}

class _AddSupplierScreenState extends ConsumerState<AddSupplierScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _repNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _notesController = TextEditingController();
  String? _photoPath;
  bool _isSaving = false;
  bool _hasUnsavedChanges = false;

  @override
  void initState() {
    super.initState();
    for (final controller in [
      _nameController,
      _repNameController,
      _emailController,
      _phoneController,
      _notesController,
    ]) {
      controller.addListener(_markUnsaved);
    }
  }

  void _markUnsaved() {
    final hasText = [
      _nameController,
      _repNameController,
      _emailController,
      _phoneController,
      _notesController,
    ].any((controller) => controller.text.isNotEmpty);
    if (hasText && !_hasUnsavedChanges) {
      setState(() => _hasUnsavedChanges = true);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _repNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();

    final viewModel = ref.read(supplierViewModelProvider);
    final authViewModel = ref.read(authViewModelProvider);
    final userId = authViewModel.currentUser!.id;

    final bool saved;
    try {
      saved = await confirmOrQueue(
        viewModel.addSupplier(
          userId: userId,
          name: _nameController.text.trim(),
          representativeName: _repNameController.text.isNotEmpty
              ? _repNameController.text
              : null,
          email: _emailController.text.isNotEmpty
              ? _emailController.text
              : null,
          phoneNumber: _phoneController.text.replaceAll(RegExp(r'[^0-9]'), ''),
          photoPath: _photoPath,
          notes: _notesController.text.isNotEmpty
              ? _notesController.text
              : null,
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _isSaving = false);
        SnackbarService.showError(
          context,
          'Não foi possível salvar o fornecedor. Tente novamente.',
        );
      }
      return;
    }

    if (mounted) {
      setState(() => _isSaving = false);
      if (saved) {
        SnackbarService.showSuccess(context, 'Fornecedor salvo com sucesso!');
      } else {
        SnackbarService.showInfo(
          context,
          'Salvo neste aparelho. Será sincronizado quando houver conexão.',
        );
      }
      _hasUnsavedChanges = false;
      Navigator.of(context).pop();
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
        appBar: AppBar(title: const Text('Adicionar Fornecedor')),
        body: AppAnimations.fadeInFromBottom(
          AppFormPageBody(
            form: SupplierForm(
              isEditing: true,
              formKey: _formKey,
              nameController: _nameController,
              repNameController: _repNameController,
              emailController: _emailController,
              phoneController: _phoneController,
              notesController: _notesController,
              photoPath: _photoPath,
              onPhotoChanged: (path) {
                setState(() {
                  _photoPath = path;
                  _hasUnsavedChanges = true;
                });
              },
            ),
            action: AppButton(
              label: 'Salvar Fornecedor',
              onPressed: _submit,
              isLoading: _isSaving,
            ),
          ),

          context: context,
        ),
      ),
    );
  }
}
