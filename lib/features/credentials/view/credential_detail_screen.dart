import 'package:passfin/core/design_system/surfaces/app_surfaces.dart';
import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/config/app_theme.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/app/utils/widget_to_image.dart';
import 'package:passfin/core/design_system/borders/app_borders.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/design_system/widgets/app_card.dart';
import 'package:passfin/core/design_system/widgets/app_status_badge.dart';
import 'package:passfin/core/models/credential_model.dart';
import 'package:passfin/core/models/folder_model.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/core/security/vault_crypto.dart';
import 'package:passfin/core/services/sensitive_clipboard.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/credentials/viewmodel/credential_viewmodel.dart';
import 'package:mask_text_input_formatter/mask_text_input_formatter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../widgets/credential_form.dart';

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
  bool _decryptionError = false;
  bool _isPasswordVisible = false;
  late String _decryptedPassword;

  final _phoneMaskFormatter = MaskTextInputFormatter(
    mask: '(##) #####-####',
    filter: {"#": RegExp(r'[0-9]')},
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    try {
      _decryptedPassword = ref
          .read(credentialViewModelProvider)
          .decryptPassword(
            widget.credential.encryptedPassword,
            recordId: widget.credential.id,
          );
    } on VaultException {
      _decryptionError = true;
      _decryptedPassword = '';
    }

    _locationController = TextEditingController(
      text: widget.credential.location,
    );
    _loginController = TextEditingController(text: widget.credential.login);
    _passwordController = TextEditingController(
      text: _decryptionError ? '' : _decryptedPassword,
    );
    _emailController = TextEditingController(text: widget.credential.email);
    _phoneController = TextEditingController(
      text: _phoneMaskFormatter.maskText(widget.credential.phoneNumber ?? ''),
    );
    _notesController = TextEditingController(text: widget.credential.notes);
    _logoPath = widget.credential.logoPath;
    _selectedFolderId = widget.credential.folderId;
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
    if (_isSaving || !_formKey.currentState!.validate()) return;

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
      await viewModel.updateCredential(
        userId: userId,
        originalCredential: widget.credential,
        location: _locationController.text,
        login: _loginController.text,
        newPlainPassword: _passwordController.text,
        email: _emailController.text,
        phoneNumber: _phoneMaskFormatter.unmaskText(_phoneController.text),
        notes: _notesController.text,
        logoPath: _logoPath,
        folderId: _selectedFolderId,
      );
      if (!scaffoldContext.mounted) return;
      SnackbarService.showSuccess(
        scaffoldContext,
        'Credencial atualizada com sucesso!',
      );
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

  void _showExportOptions() {
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: AppBorders.borderRadiusVerticalXL,
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 16.0, top: 8.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 4,
                ),
                leading: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.light_mode,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                title: const Text(
                  'Exportar com fundo claro',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _exportCredential(false);
                },
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 4,
                ),
                leading: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.dark_mode,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                title: const Text(
                  'Exportar com fundo escuro',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _exportCredential(true);
                },
              ),
            ],
          ),
        ),
      ),
      sheetAnimationStyle: AppAnimations.routeStyle(context),
    );
  }

  Future<void> _exportCredential(bool isDark) async {
    setState(() => _isExporting = true);
    HapticFeedback.lightImpact();

    final exportTheme = isDark ? AppTheme.darkTheme : AppTheme.lightTheme;
    final ticketWidget = _buildCredentialTicket(exportTheme);

    final bytes = await WidgetToImage.captureWidgetFromProvider(
      context,
      ticketWidget,
      wait: const Duration(milliseconds: 500),
    );

    if (!mounted) return;

    if (bytes != null) {
      try {
        final directory = await getTemporaryDirectory();
        final sanitizedName = widget.credential.location.replaceAll(
          RegExp(r'\W+'),
          '_',
        );
        final imagePath = '${directory.path}/credencial_$sanitizedName.png';
        final imageFile = File(imagePath);
        await imageFile.writeAsBytes(bytes);

        final RenderBox? box = mounted
            ? context.findRenderObject() as RenderBox?
            : null;
        final params = ShareParams(
          files: [XFile(imagePath)],
          text: 'Credencial: ${widget.credential.location}',
          sharePositionOrigin: box != null
              ? box.localToGlobal(Offset.zero) & box.size
              : null,
        );

        await SharePlus.instance.share(params);
      } catch (e) {
        if (mounted) {
          SnackbarService.showError(
            context,
            'Erro ao compartilhar a credencial.',
          );
        }
      }
    } else {
      if (mounted) {
        SnackbarService.showError(context, 'Erro ao gerar a imagem.');
      }
    }

    if (mounted) setState(() => _isExporting = false);
  }

  Widget _buildFallbackIcon(ThemeData theme) {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.1),
        borderRadius: AppBorders.borderRadiusL,
      ),
      child: Icon(
        Icons.lock_outline,
        color: theme.colorScheme.primary,
        size: 28,
      ),
    );
  }

  Widget _buildLogoWidget(String pathOrBase64, ThemeData theme) {
    bool isBase64 = pathOrBase64.length > 500;
    String cleanBase64 = pathOrBase64;

    if (isBase64 && cleanBase64.contains(',')) {
      cleanBase64 = cleanBase64.split(',').last;
    }

    if (isBase64) {
      try {
        return Image.memory(
          base64Decode(cleanBase64),
          width: 56,
          height: 56,
          fit: BoxFit.cover,
        );
      } catch (e) {
        return _buildFallbackIcon(theme);
      }
    } else {
      return Image.file(
        File(pathOrBase64),
        width: 56,
        height: 56,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => _buildFallbackIcon(theme),
      );
    }
  }

  Widget _buildCredentialTicket(ThemeData theme) {
    return Theme(
      data: theme,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Material(
          type: MaterialType.transparency,
          child: Container(
            width: 400,
            padding: const EdgeInsets.all(AppSpacing.xxl),
            decoration: AppSurfaces.panel(context),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (_logoPath != null && _logoPath!.trim().isNotEmpty)
                      ClipRRect(
                        borderRadius: AppBorders.borderRadiusL,
                        child: _buildLogoWidget(_logoPath!, theme),
                      )
                    else
                      _buildFallbackIcon(theme),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        _locationController.text.trim(),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Divider(height: 1, color: theme.colorScheme.outlineVariant),
                const SizedBox(height: 24),
                if (_loginController.text.trim().isNotEmpty)
                  _buildTicketRow(
                    Icons.person,
                    'Login',
                    _loginController.text.trim(),
                    theme,
                  ),
                if (_passwordController.text.trim().isNotEmpty)
                  _buildTicketRow(
                    Icons.vpn_key,
                    'Senha',
                    _passwordController.text.trim(),
                    theme,
                  ),
                if (_emailController.text.trim().isNotEmpty)
                  _buildTicketRow(
                    Icons.email,
                    'E-mail',
                    _emailController.text.trim(),
                    theme,
                  ),
                if (_phoneController.text
                    .replaceAll(RegExp(r'[^0-9]'), '')
                    .isNotEmpty)
                  _buildTicketRow(
                    Icons.phone,
                    'Telefone',
                    _phoneController.text.trim(),
                    theme,
                  ),
                if (_notesController.text.trim().isNotEmpty)
                  _buildTicketRow(
                    Icons.notes,
                    'Observações',
                    _notesController.text.trim(),
                    theme,
                  ),
                const SizedBox(height: 16),
                Center(
                  child: Text(
                    'GERADO VIA KEYBUDGET',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.primary.withValues(alpha: 0.8),
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTicketRow(
    IconData icon,
    String label,
    String value,
    ThemeData theme,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 20, color: theme.colorScheme.primary),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(credentialViewModelProvider);
    final theme = Theme.of(context);

    return AppPageScaffold(
      maxContentWidth: 960,
      appBar: AppBar(
        title: Text(_isEditing ? 'Editar Credencial' : 'Detalhes'),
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
                    onPressed: _showExportOptions,
                  ),
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Editar',
              onPressed: () => setState(() => _isEditing = true),
            ),
            IconButton(
              icon: Icon(Icons.delete_outline, color: theme.colorScheme.error),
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
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: _isEditing
              ? Column(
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
                        isEditing: _isEditing,
                        availableFolders: vm.allFolders,
                        selectedFolderId: _selectedFolderId,
                        onFolderChanged: (folderId) {
                          setState(() {
                            _selectedFolderId = folderId;
                          });
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SizedBox(
                      width: double.infinity,
                      child: AppButton(
                        onPressed: _saveChanges,
                        isLoading: _isSaving,
                        label: 'Salvar Alterações',
                      ),
                    ),
                  ],
                )
              : _buildDetailContent(theme, vm),
        ),

        context: context,
      ),
    );
  }

  Widget _buildDetailContent(ThemeData theme, CredentialViewModel vm) {
    Folder? folder;
    if (_selectedFolderId != null) {
      folder = vm.allFolders
          .where((f) => f.id == _selectedFolderId)
          .firstOrNull;
    }

    final hasComplements =
        _emailController.text.trim().isNotEmpty ||
        _phoneController.text.replaceAll(RegExp(r'[^0-9]'), '').isNotEmpty ||
        _notesController.text.trim().isNotEmpty;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Column(
              children: [
                if (_logoPath != null && _logoPath!.trim().isNotEmpty)
                  ClipRRect(
                    borderRadius: AppBorders.borderRadiusL,
                    child: _buildLogoWidget(_logoPath!, theme),
                  )
                else
                  _buildFallbackIcon(theme),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _locationController.text.trim(),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onSurface,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (folder != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  AppStatusBadge(
                    label: folder.name,
                    variant: AppBadgeVariant.neutral,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _buildDetailCard(
            theme: theme,
            title: 'IDENTIFICAÇÃO',
            icon: Icons.badge_outlined,
            children: [
              _buildDetailRow(
                context: context,
                icon: Icons.language_outlined,
                label: 'Local / Serviço',
                value: _locationController.text.trim(),
              ),
              Divider(
                height: 1,
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
              ),
              _buildDetailRow(
                context: context,
                icon: Icons.person_outline,
                label: 'Login / Usuário',
                value: _loginController.text.trim(),
                onCopy: () {
                  Clipboard.setData(
                    ClipboardData(text: _loginController.text.trim()),
                  );
                  HapticFeedback.lightImpact();
                  SnackbarService.showSuccess(context, 'Login copiado!');
                },
                copyTooltip: 'Copiar login',
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _buildDetailCard(
            theme: theme,
            title: 'ACESSO',
            icon: Icons.lock_outline,
            children: [
              if (_decryptionError)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Row(
                    children: [
                      Icon(
                        Icons.lock_reset,
                        color: theme.colorScheme.error,
                        size: 28,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Erro de descriptografia',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.error,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Não foi possível descriptografar esta senha com a chave atual.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(() => _isEditing = true),
                        child: const Text('Redefinir'),
                      ),
                    ],
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                  child: Row(
                    children: [
                      Icon(
                        Icons.key_outlined,
                        size: 20,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Senha',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Semantics(
                              label: _isPasswordVisible
                                  ? 'Senha visível'
                                  : 'Senha oculta',
                              child: Text(
                                _isPasswordVisible
                                    ? _decryptedPassword
                                    : '••••••••••••',
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: _isPasswordVisible ? 0.5 : 2.0,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          _isPasswordVisible
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                        tooltip: _isPasswordVisible
                            ? 'Ocultar senha'
                            : 'Mostrar senha',
                        onPressed: () {
                          setState(() {
                            _isPasswordVisible = !_isPasswordVisible;
                          });
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.copy_outlined),
                        tooltip: 'Copiar senha',
                        onPressed: () async {
                          await SensitiveClipboard.copyPassword(
                            _decryptedPassword,
                          );
                          if (!mounted) return;
                          HapticFeedback.lightImpact();
                          SnackbarService.showSuccess(
                            context,
                            'Senha copiada por 30 segundos',
                          );
                        },
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (hasComplements) ...[
            const SizedBox(height: AppSpacing.md),
            _buildDetailCard(
              theme: theme,
              title: 'COMPLEMENTOS',
              icon: Icons.notes_outlined,
              children: [
                if (_emailController.text.trim().isNotEmpty) ...[
                  _buildDetailRow(
                    context: context,
                    icon: Icons.email_outlined,
                    label: 'E-mail',
                    value: _emailController.text.trim(),
                    onCopy: () {
                      Clipboard.setData(
                        ClipboardData(text: _emailController.text.trim()),
                      );
                      HapticFeedback.lightImpact();
                      SnackbarService.showSuccess(context, 'E-mail copiado!');
                    },
                    copyTooltip: 'Copiar e-mail',
                  ),
                ],
                if (_phoneController.text
                    .replaceAll(RegExp(r'[^0-9]'), '')
                    .isNotEmpty) ...[
                  Divider(
                    height: 1,
                    color: theme.colorScheme.outlineVariant.withValues(
                      alpha: 0.5,
                    ),
                  ),
                  _buildDetailRow(
                    context: context,
                    icon: Icons.phone_outlined,
                    label: 'Telefone',
                    value: _phoneController.text.trim(),
                    onCopy: () {
                      Clipboard.setData(
                        ClipboardData(text: _phoneController.text.trim()),
                      );
                      HapticFeedback.lightImpact();
                      SnackbarService.showSuccess(context, 'Telefone copiado!');
                    },
                    copyTooltip: 'Copiar telefone',
                  ),
                ],
                if (_notesController.text.trim().isNotEmpty) ...[
                  Divider(
                    height: 1,
                    color: theme.colorScheme.outlineVariant.withValues(
                      alpha: 0.5,
                    ),
                  ),
                  _buildDetailRow(
                    context: context,
                    icon: Icons.edit_note_outlined,
                    label: 'Observações',
                    value: _notesController.text.trim(),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailCard({
    required ThemeData theme,
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: AppSpacing.xs),
              Text(
                title,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                  letterSpacing: 1.1,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ...children,
        ],
      ),
    );
  }

  Widget _buildDetailRow({
    required BuildContext context,
    required IconData icon,
    required String label,
    required String value,
    VoidCallback? onCopy,
    String? copyTooltip,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          if (onCopy != null)
            IconButton(
              icon: const Icon(Icons.copy_outlined, size: 18),
              tooltip: copyTooltip,
              onPressed: onCopy,
            ),
        ],
      ),
    );
  }
}
