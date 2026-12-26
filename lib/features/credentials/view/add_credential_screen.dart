import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/design_system/widgets/app_discard_dialog.dart';
import 'package:passfin/core/design_system/widgets/app_form_page_body.dart';
import 'package:passfin/core/utils/formatters.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/credentials/viewmodel/credential_viewmodel.dart';
import 'package:passfin/features/credentials/domain/credential_login_autofill.dart';

import '../widgets/credential_form.dart';

class AddCredentialScreen extends ConsumerStatefulWidget {
  const AddCredentialScreen({super.key});

  @override
  ConsumerState<AddCredentialScreen> createState() =>
      _AddCredentialScreenState();
}

class _AddCredentialScreenState extends ConsumerState<AddCredentialScreen> {
  final _formKey = GlobalKey<FormState>();
  final _locationController = TextEditingController();
  final _loginController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _notesController = TextEditingController();
  String? _logoPath;
  String? _selectedFolderId;
  bool _isSaving = false;
  bool _hasUnsavedChanges = false;
  String? _autoEmail;
  String? _autoPhone;

  @override
  void initState() {
    super.initState();
    _loginController.addListener(_updateFields);
    final vm = ref.read(credentialViewModelProvider);
    _selectedFolderId = vm.currentFolderId;
  }

  @override
  void dispose() {
    _locationController.dispose();
    _loginController.removeListener(_updateFields);
    _loginController.dispose();
    _passwordController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _updateFields() {
    final email = CredentialLoginAutofill.email(_loginController.text);
    final phone = CredentialLoginAutofill.phone(_loginController.text);
    if (_autoEmail != null && _emailController.text == _autoEmail) {
      _emailController.clear();
    }
    if (_autoPhone != null && _phoneController.text == _autoPhone) {
      _phoneController.clear();
    }
    _autoEmail = null;
    _autoPhone = null;
    if (email != null && _emailController.text.isEmpty) {
      _emailController.text = email;
      _autoEmail = email;
    }
    if (phone != null && _phoneController.text.isEmpty) {
      final masked = formatPhone(phone);
      _phoneController.text = masked;
      _autoPhone = masked;
    }
  }

  void _submit() async {
    if (_isSaving) return;
    final invalid = _formKey.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      Scrollable.ensureVisible(invalid.first.context);
      return;
    }

    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();

    final credentialViewModel = ref.read(credentialViewModelProvider);
    final authViewModel = ref.read(authViewModelProvider);
    final userId = authViewModel.currentUser!.id;
    final bool confirmed;

    try {
      confirmed = await credentialViewModel.addCredential(
        userId: userId,
        location: _locationController.text,
        login: _loginController.text,
        plainPassword: _passwordController.text,
        email: _emailController.text.isNotEmpty ? _emailController.text : null,
        phoneNumber: _phoneController.text.isNotEmpty
            ? _phoneController.text.replaceAll(RegExp(r'[^0-9]'), '')
            : null,
        notes: _notesController.text.isNotEmpty ? _notesController.text : null,
        logoPath: _logoPath,
        folderId: _selectedFolderId,
      );
    } catch (_) {
      if (mounted) {
        setState(() => _isSaving = false);
        SnackbarService.showError(
          context,
          'Não foi possível salvar a credencial. Tente novamente.',
        );
      }
      return;
    }

    if (mounted) {
      if (!confirmed) {
        SnackbarService.showInfo(
          context,
          'Salvo neste aparelho. Será sincronizado quando houver conexão.',
        );
      }
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(credentialViewModelProvider);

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
        appBar: AppBar(title: const Text('Adicionar credencial')),
        body: AppAnimations.fadeInFromBottom(
          AppFormPageBody(
            form: CredentialForm(
              formKey: _formKey,
              locationController: _locationController,
              loginController: _loginController,
              passwordController: _passwordController,
              emailController: _emailController,
              phoneController: _phoneController,
              notesController: _notesController,
              logoPath: _logoPath,
              onLogoChanged: (path) {
                setState(() {
                  _logoPath = path;
                  _hasUnsavedChanges = true;
                });
              },
              isEditing: true,
              availableFolders: vm.allFolders,
              selectedFolderId: _selectedFolderId,
              onFolderChanged: (folderId) {
                setState(() {
                  _selectedFolderId = folderId;
                  _hasUnsavedChanges = true;
                });
              },
              onChanged: () {
                if (!_hasUnsavedChanges) {
                  setState(() => _hasUnsavedChanges = true);
                }
              },
            ),
            action: AppButton(
              onPressed: _submit,
              isLoading: _isSaving,
              label: 'Salvar credencial',
            ),
          ),

          context: context,
        ),
      ),
    );
  }
}
