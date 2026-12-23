import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/credentials/viewmodel/credential_viewmodel.dart';
import 'package:passfin/features/credentials/domain/credential_login_autofill.dart';
import 'package:mask_text_input_formatter/mask_text_input_formatter.dart';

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
    final phoneMaskFormatter = MaskTextInputFormatter(mask: '(##) #####-####');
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
      final masked = phoneMaskFormatter.maskText(phone);
      _phoneController.text = masked;
      _autoPhone = masked;
    }
  }

  void _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();

    final credentialViewModel = ref.read(credentialViewModelProvider);
    final authViewModel = ref.read(authViewModelProvider);
    final userId = authViewModel.currentUser!.id;
    final phoneMaskFormatter = MaskTextInputFormatter(mask: '(##) #####-####');

    try {
      await credentialViewModel.addCredential(
        userId: userId,
        location: _locationController.text,
        login: _loginController.text,
        plainPassword: _passwordController.text,
        email: _emailController.text.isNotEmpty ? _emailController.text : null,
        phoneNumber: _phoneController.text.isNotEmpty
            ? phoneMaskFormatter.unmaskText(_phoneController.text)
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
      setState(() => _isSaving = false);
      _hasUnsavedChanges = false;
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(credentialViewModelProvider);
    final theme = Theme.of(context);

    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Descartar alterações?'),
            content: const Text(
              'Você tem alterações não salvas. Deseja sair sem salvar?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancelar'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
                child: const Text('Sair'),
              ),
            ],
          ),
          animationStyle: AppAnimations.routeStyle(context),
        );
        if (shouldPop ?? false) {
          if (context.mounted) {
            setState(() => _hasUnsavedChanges = false);
            Navigator.of(context).pop(result);
          }
        }
      },
      child: AppPageScaffold(
        maxContentWidth: 760,
        appBar: AppBar(title: const Text('Adicionar Credencial')),
        body: AppAnimations.fadeInFromBottom(
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              children: [
                Expanded(
                  child: CredentialForm(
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
                ),
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  width: double.infinity,
                  child: AppButton(
                    onPressed: _submit,
                    isLoading: _isSaving,
                    label: 'Salvar Credencial',
                  ),
                ),
              ],
            ),
          ),

          context: context,
        ),
      ),
    );
  }
}
