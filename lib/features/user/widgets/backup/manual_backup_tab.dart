import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/theme/app_semantic_colors.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/design_system/widgets/app_card.dart';
import 'package:passfin/core/design_system/widgets/app_text_field.dart';
import 'package:passfin/core/import_export/backup_service.dart';
import 'package:passfin/core/import_export/raw_storage.dart';
import 'package:passfin/core/operations/session_context.dart';
import 'package:passfin/core/security/vault_session.dart';
import 'package:passfin/core/services/drive_service.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:share_plus/share_plus.dart';

class ManualBackupTab extends ConsumerStatefulWidget {
  const ManualBackupTab({super.key});

  @override
  ConsumerState<ManualBackupTab> createState() => _ManualBackupTabState();
}

class _ManualBackupTabState extends ConsumerState<ManualBackupTab>
    with AutomaticKeepAliveClientMixin {
  final _formKey = GlobalKey<FormState>();
  final _createPassController = TextEditingController();
  final _createConfirmPassController = TextEditingController();
  bool _obscureCreatePass = true;
  bool _isCreatingBackup = false;
  bool _isSharing = false;
  String _createProgressStatus = '';
  double _createProgressValue = 0.0;
  BackupResultData? _lastBackupResult;

  final Map<String, bool> _selectedModules = {
    'expenses': true,
    'recurring_expenses': true,
    'credentials': true,
    'categories': true,
    'folders': true,
    'suppliers': true,
    'documents': true,
    'profile': true,
  };

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _createPassController.dispose();
    _createConfirmPassController.dispose();
    super.dispose();
  }

  String _getModuleLabel(String key) {
    switch (key) {
      case 'expenses':
        return 'Despesas e Lançamentos';
      case 'recurring_expenses':
        return 'Despesas Recorrentes';
      case 'credentials':
        return 'Credenciais e Senhas do Cofre';
      case 'categories':
        return 'Categorias';
      case 'folders':
        return 'Pastas do Cofre';
      case 'suppliers':
        return 'Fornecedores';
      case 'documents':
        return 'Documentos e Versões';
      case 'profile':
        return 'Preferências do Perfil';
      default:
        return key;
    }
  }

  Future<void> _handleCreateBackup() async {
    if (!_formKey.currentState!.validate()) return;
    final password = _createPassController.text;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      SnackbarService.showError(context, 'Usuário não autenticado.');
      return;
    }

    setState(() {
      _isCreatingBackup = true;
      _createProgressStatus = 'Iniciando...';
      _createProgressValue = 0.0;
      _lastBackupResult = null;
    });

    try {
      final sessionContext = SessionContext(
        userId: user.uid,
        sessionGeneration: 1,
      );
      final rawReader = FirestoreRawStorage();
      final backupService = BackupService(
        rawReader: rawReader,
        sessionContext: sessionContext,
        encryptionService: ref.read(vaultSessionProvider).isReady
            ? ref.read(vaultSessionProvider).encryption
            : null,
        driveService: DriveService(),
      );

      final selectedList = _selectedModules.entries
          .where((e) => e.value)
          .map((e) => e.key)
          .toList();

      final result = await backupService.createBackup(
        password: password,
        selectedModules: selectedList,
        onProgress: (status, progress) {
          if (mounted) {
            setState(() {
              _createProgressStatus = status;
              _createProgressValue = progress;
            });
          }
        },
      );

      if (mounted) {
        setState(() {
          _isCreatingBackup = false;
        });

        if (result.isSuccess && result.data != null) {
          setState(() {
            _lastBackupResult = result.data;
          });
          SnackbarService.showSuccess(
            context,
            'Backup .kbudget gerado e verificado com sucesso!',
          );
        } else {
          SnackbarService.showError(
            context,
            result.safeError ?? 'Falha ao gerar backup.',
          );
        }
      }
    } on DriveAuthorizationCancelled {
      if (mounted) setState(() => _isCreatingBackup = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isCreatingBackup = false;
        });
        SnackbarService.showError(
          context,
          'Não foi possível gerar o backup. Tente novamente.',
        );
      }
    }
  }

  Future<void> _share(Future<void> Function(File file) action) async {
    final file = _lastBackupResult?.localFile;
    if (file == null || _isSharing) return;
    setState(() => _isSharing = true);
    try {
      await action(file);
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  Future<void> _shareBackupFile() => _share((file) async {
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], text: 'Backup PassFin (.kbudget)'),
    );
  });

  Future<void> _uploadBackupToDrive() => _share((file) async {
    try {
      final res = await DriveService().uploadFile(
        file,
        (p0, p1) {},
        isBackup: true,
      );
      if (!mounted) return;
      if (res?.id != null) {
        SnackbarService.showSuccess(
          context,
          'Backup salvo na pasta Backup do Google Drive!',
        );
      } else {
        SnackbarService.showError(
          context,
          'Não foi possível enviar ao Drive. Verifique a conexão e o Google Drive nos Ajustes.',
        );
      }
    } on DriveAuthorizationCancelled {
      return;
    } catch (_) {
      if (mounted) {
        SnackbarService.showError(
          context,
          'Não foi possível enviar o backup. Tente novamente.',
        );
      }
    }
  });

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final hasModule = _selectedModules.containsValue(true);
    return PopScope(
      canPop: !_isCreatingBackup,
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                padding: EdgeInsets.zero,
                child: const Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.shield_outlined, color: Colors.blueAccent),
                      SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'O formato .kbudget é criptografado com AES-256-GCM e chave derivada por senha (PBKDF2). '
                          'A senha escolhida não pode ser recuperada caso esquecida.',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Crie uma cópia quando quiser. Escolha uma senha para este arquivo e guarde-a para restaurá-lo depois. A senha do backup automático é independente.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Módulos Incluídos no Pacote',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              ..._selectedModules.keys.map((key) {
                return CheckboxListTile(
                  title: Text(_getModuleLabel(key)),
                  value: _selectedModules[key],
                  onChanged: _isCreatingBackup
                      ? null
                      : (val) {
                          setState(() {
                            _selectedModules[key] = val ?? false;
                          });
                        },
                );
              }),
              if (!hasModule)
                Text(
                  'Selecione ao menos um módulo.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Proteção por Senha',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                controller: _createPassController,
                label: 'Senha de Criptografia do Backup',
                hint: 'Mínimo 6 caracteres',
                obscureText: _obscureCreatePass,
                autocorrect: false,
                enableSuggestions: false,
                prefixIcon: Icons.lock_outline,
                validator: (value) => (value ?? '').length < 6
                    ? 'A senha de proteção deve conter no mínimo 6 caracteres.'
                    : null,
                suffixIcon: IconButton(
                  tooltip: _obscureCreatePass
                      ? 'Mostrar senha'
                      : 'Ocultar senha',
                  icon: Icon(
                    _obscureCreatePass
                        ? Icons.visibility_off
                        : Icons.visibility,
                  ),
                  onPressed: () {
                    setState(() {
                      _obscureCreatePass = !_obscureCreatePass;
                    });
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                controller: _createConfirmPassController,
                label: 'Confirmar Senha do Backup',
                obscureText: _obscureCreatePass,
                autocorrect: false,
                enableSuggestions: false,
                prefixIcon: Icons.lock_reset,
                validator: (value) => value != _createPassController.text
                    ? 'A confirmação de senha não coincide com a senha informada.'
                    : null,
              ),
              const SizedBox(height: AppSpacing.lg),
              if (_isCreatingBackup) ...[
                LinearProgressIndicator(value: _createProgressValue),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  _createProgressStatus,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              AppButton(
                label: 'Gerar Pacote de Backup (.kbudget)',
                icon: Icons.lock,
                isLoading: _isCreatingBackup,
                isFullWidth: true,
                onPressed: _isCreatingBackup || !hasModule
                    ? null
                    : _handleCreateBackup,
              ),
              if (_lastBackupResult != null) ...[
                const SizedBox(height: AppSpacing.lg),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.check_circle,
                              color: Theme.of(context)
                                  .extension<AppSemanticColors>()
                                  ?.onSuccessContainer,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                'Backup Gerado com Sucesso',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                          ],
                        ),
                        const Divider(),
                        Text('ID: ${_lastBackupResult!.manifest.backupId}'),
                        Text(
                          'Tamanho: ${(_lastBackupResult!.envelopeBytes.length / 1024).toStringAsFixed(1)} KB',
                        ),
                        Text(
                          'Completude: ${_lastBackupResult!.completeness.isComplete ? "Completo" : "Parcial com avisos"}',
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppButton(
                          label: 'Compartilhar',
                          icon: Icons.share,
                          variant: AppButtonVariant.outline,
                          isFullWidth: true,
                          onPressed: _isSharing ? null : _shareBackupFile,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        AppButton(
                          label: 'Salvar no Drive',
                          icon: Icons.cloud_upload,
                          isFullWidth: true,
                          onPressed: _isSharing ? null : _uploadBackupToDrive,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
