import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/config/app_theme.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/app/utils/widget_to_image.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/design_system/widgets/app_discard_dialog.dart';
import 'package:passfin/core/design_system/widgets/app_form_page_body.dart';
import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:passfin/core/models/credential_model.dart';
import 'package:passfin/core/security/vault_crypto.dart';
import 'package:passfin/core/security/vault_session.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/core/utils/formatters.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/credentials/viewmodel/credential_viewmodel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../widgets/credential_details_view.dart';
import '../widgets/credential_export_sheet.dart';
import '../widgets/credential_form.dart';
import '../widgets/credential_ticket.dart';

class CredentialDetailScreen extends ConsumerStatefulWidget {
  final Credential credential;

  const CredentialDetailScreen({super.key, required this.credential});

  @override
  ConsumerState<CredentialDetailScreen> createState() =>
      _CredentialDetailScreenState();
}

class _CredentialDetailScreenState extends ConsumerState<CredentialDetailScreen>
    with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _locationController;
  late TextEditingController _loginController;
  late TextEditingController _passwordController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  late TextEditingController _notesController;
  String? _logoPath;
  String? _selectedFolderId;
  bool _isEditing = false;
  bool _isSaving = false;
  bool _isExporting = false;
  bool _hasUnsavedChanges = false;
  bool _decryptionError = false;
  bool _isPasswordVisible = false;
  late String _decryptedPassword;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final password = _decrypt();
    _decryptionError = password == null;
    _decryptedPassword = password ?? '';

    _locationController = TextEditingController(
      text: widget.credential.location,
    );
    _loginController = TextEditingController(text: widget.credential.login);
    _passwordController = TextEditingController(text: _decryptedPassword);
    _emailController = TextEditingController(text: widget.credential.email);
    _phoneController = TextEditingController(
      text: formatPhone(widget.credential.phoneNumber ?? ''),
    );
    _notesController = TextEditingController(text: widget.credential.notes);
    _logoPath = widget.credential.logoPath;
    _selectedFolderId = widget.credential.folderId;
  }

  String? _decrypt() {
    try {
      return ref
          .read(credentialViewModelProvider)
          .decryptPassword(
            widget.credential.encryptedPassword,
            recordId: widget.credential.id,
          );
    } on VaultException {
      return null;
    }
  }

  void _retryDecryption(VaultSession vault) {
    if (!_decryptionError || !vault.isReady) return;
    final password = _decrypt();
    if (password == null) return;
    final hadUnsavedChanges = _hasUnsavedChanges;
    _decryptionError = false;
    _decryptedPassword = password;
    if (_passwordController.text.isEmpty) _passwordController.text = password;
    setState(() => _hasUnsavedChanges = hadUnsavedChanges);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _isPasswordVisible) {
      setState(() {
        _isPasswordVisible = false;
      });
    }
  }

  @override
  void deactivate() {
    _isPasswordVisible = false;
    super.deactivate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _locationController.dispose();
    _loginController.dispose();
    _passwordController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _saveChanges() async {
    if (_isSaving) return;
    final invalid = _formKey.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      Scrollable.ensureVisible(invalid.first.context);
      return;
    }

    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();

    final authViewModel = ref.read(authViewModelProvider);
    final viewModel = ref.read(credentialViewModelProvider);
    final scaffoldContext = context;
    final navigator = Navigator.of(context);
    final userId = authViewModel.currentUser?.id;
    try {
      if (userId == null) {
        throw const VaultException(
          VaultErrorCode.unavailable,
          'Entre na sua conta antes de salvar.',
        );
      }
      final confirmed = await viewModel.updateCredential(
        userId: userId,
        originalCredential: widget.credential,
        location: _locationController.text,
        login: _loginController.text,
        newPlainPassword: _passwordController.text,
        email: _emailController.text,
        phoneNumber: _phoneController.text.replaceAll(RegExp(r'[^0-9]'), ''),
        notes: _notesController.text,
        logoPath: _logoPath,
        folderId: _selectedFolderId,
      );
      if (!scaffoldContext.mounted) return;
      if (confirmed) {
        SnackbarService.showSuccess(
          scaffoldContext,
          'Credencial atualizada com sucesso!',
        );
      } else {
        SnackbarService.showInfo(
          scaffoldContext,
          'Salvo neste aparelho. Será sincronizado quando houver conexão.',
        );
      }
      navigator.pop();
    } catch (error) {
      if (scaffoldContext.mounted) {
        SnackbarService.showError(
          scaffoldContext,
          error is VaultException
              ? error.message
              : 'Não foi possível salvar a credencial. Tente novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _deleteCredential() async {
    HapticFeedback.mediumImpact();
    final authViewModel = ref.read(authViewModelProvider);
    final viewModel = ref.read(credentialViewModelProvider);
    final currentContext = context;
    final screenNavigator = Navigator.of(context);
    final deletedCredential = widget.credential;

    final userId = authViewModel.currentUser!.id;
    try {
      await viewModel.deleteCredential(userId, deletedCredential.id!);
    } catch (_) {
      if (currentContext.mounted) {
        SnackbarService.showError(
          currentContext,
          'Não foi possível mover a credencial para a lixeira.',
        );
      }
      return;
    }

    if (!currentContext.mounted) return;
    SnackbarService.showSuccess(
      currentContext,
      'Credencial movida para a lixeira.',
    );
    screenNavigator.pop();
  }

  Future<void> _exportCredential() async {
    final isDark = await showCredentialExportSheet(context);
    if (isDark == null || !mounted) return;
    final confirmed = await confirmSensitiveExport(
      context,
      title: 'Exportar credencial?',
      message: 'A imagem inclui a senha em texto legível. Compartilhe somente com um destino confiável.',
    );
    if (!confirmed || !mounted) return;

    setState(() => _isExporting = true);
    HapticFeedback.lightImpact();
    File? imageFile;
    try {
      final bytes = await WidgetToImage.captureWidgetFromProvider(
        context,
        CredentialTicket(
          theme: isDark ? AppTheme.darkTheme : AppTheme.lightTheme,
          logoPath: _logoPath,
          location: _locationController.text,
          login: _loginController.text,
          password: _passwordController.text,
          email: _emailController.text,
          phone: _phoneController.text,
          notes: _notesController.text,
        ),
        wait: const Duration(milliseconds: 500),
      );
      if (!mounted) return;
      if (bytes == null) {
        SnackbarService.showError(context, 'Erro ao gerar a imagem.');
        return;
      }
      final directory = await getTemporaryDirectory();
      final sanitizedName = widget.credential.location.replaceAll(
        RegExp(r'\W+'),
        '_',
      );
      imageFile = File('${directory.path}/credencial_$sanitizedName.png');
      await imageFile.writeAsBytes(bytes);

      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(imageFile.path)],
          text: 'Credencial: ${widget.credential.location}',
          sharePositionOrigin: box != null
              ? box.localToGlobal(Offset.zero) & box.size
              : null,
        ),
      );
    } catch (_) {
      if (mounted) {
        SnackbarService.showError(
          context,
          'Erro ao compartilhar a credencial.',
        );
      }
    } finally {
      if (imageFile != null && await imageFile.exists()) {
        await imageFile.delete();
      }
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(credentialViewModelProvider);
    final vault = ref.watch(vaultSessionProvider);
    ref.listen(vaultSessionProvider, (_, vault) => _retryDecryption(vault));
    final theme = Theme.of(context);

    return PopScope(
      canPop: !_isSaving && !(_isEditing && _hasUnsavedChanges),
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || _isSaving) return;
        if (await confirmDiscardChanges(context) && context.mounted) {
          Navigator.of(context).pop(result);
        }
      },
      child: AppPageScaffold(
        maxContentWidth: 960,
        appBar: AppBar(
          title: Text(_isEditing ? 'Editar credencial' : 'Detalhes'),
          actions: [
            if (!_isEditing) ...[
              _isExporting
                  ? const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16.0),
                      child: Center(
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    )
                  : IconButton(
                      icon: const Icon(Icons.ios_share),
                      tooltip: 'Exportar como imagem',
                      onPressed: _exportCredential,
                    ),
              IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: 'Editar',
                onPressed: () => setState(() => _isEditing = true),
              ),
              IconButton(
                icon: Icon(
                  Icons.delete_outline,
                  color: theme.colorScheme.error,
                ),
                tooltip: 'Excluir',
                onPressed: _deleteCredential,
              ),
            ] else ...[
              IconButton(
                icon: const Icon(Icons.check),
                tooltip: 'Salvar',
                onPressed: _saveChanges,
              ),
            ],
          ],
        ),
        body: AppAnimations.fadeInFromBottom(
          _isEditing
              ? AppFormPageBody(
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
                    isEditing: _isEditing,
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
                    onPressed: _saveChanges,
                    isLoading: _isSaving,
                    label: 'Salvar alterações',
                  ),
                )
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: CredentialDetailsView(
                      logoPath: _logoPath,
                      folderName: vm.allFolders
                          .where((f) => f.id == _selectedFolderId)
                          .firstOrNull
                          ?.name,
                      location: _locationController.text,
                      login: _loginController.text,
                      password: _decryptedPassword,
                      email: _emailController.text,
                      phone: _phoneController.text,
                      notes: _notesController.text,
                      isPasswordVisible: _isPasswordVisible,
                      decryptionError: _decryptionError,
                      canResetPassword: vault.isReady,
                      onTogglePassword: () => setState(
                        () => _isPasswordVisible = !_isPasswordVisible,
                      ),
                      onResetPassword: () => setState(() => _isEditing = true),
                    ),
                  ),
                ),
          context: context,
        ),
      ),
    );
  }
}
