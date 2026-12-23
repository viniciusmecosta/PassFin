import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/design_system/widgets/app_card.dart';
import 'package:passfin/core/design_system/widgets/app_text_field.dart';
import 'package:passfin/core/import_export/backup_crypto.dart';
import 'package:passfin/core/import_export/import_plan.dart';
import 'package:passfin/core/import_export/raw_storage.dart';
import 'package:passfin/core/import_export/restore_service.dart';
import 'package:passfin/core/operations/session_context.dart';
import 'package:passfin/core/security/vault_session.dart';
import 'package:passfin/core/services/app_lock_service.dart';
import 'package:passfin/core/services/drive_service.dart';
import 'package:passfin/core/services/snackbar_service.dart';

import 'restore_plan_card.dart';

final restoreServiceProvider = Provider<RestoreService? Function()>(
  (ref) => () {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    final storage = FirestoreRawStorage();
    final vault = ref.read(vaultSessionProvider);
    return RestoreService(
      rawReader: storage,
      rawWriter: storage,
      sessionContext: SessionContext(userId: user.uid, sessionGeneration: 1),
      encryptionService: vault.isReady ? vault.encryption : null,
      driveService: DriveService(),
    );
  },
);

class RestoreBackupTab extends ConsumerStatefulWidget {
  final Uint8List? bytes;
  final String? fileName;
  final void Function(Uint8List bytes, String fileName) onFileSelected;

  const RestoreBackupTab({
    super.key,
    required this.bytes,
    required this.fileName,
    required this.onFileSelected,
  });

  @override
  ConsumerState<RestoreBackupTab> createState() => _RestoreBackupTabState();
}

class _RestoreBackupTabState extends ConsumerState<RestoreBackupTab>
    with AutomaticKeepAliveClientMixin, WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  final _restorePassController = TextEditingController();
  final _restoreLegacyKeyController = TextEditingController();
  bool _legacyPasswordsReviewed = false;
  final _revealedRestorePasswords = <String>{};
  bool _obscureRestorePass = true;
  bool _isPreviewing = false;
  bool _isRestoring = false;
  String _restoreProgressStatus = '';
  double _restoreProgressValue = 0.0;
  ImportPlan? _importPlan;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant RestoreBackupTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.bytes, oldWidget.bytes)) _importPlan = null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _restorePassController.dispose();
    _restoreLegacyKeyController.dispose();
    super.dispose();
  }

  Future<void> _pickRestoreFile() async {
    final appLock = ref.read(appLockServiceProvider);
    appLock.beginExternalPick();
    final PlatformFile? selected;
    try {
      selected = await FilePicker.pickFile(type: FileType.any);
    } finally {
      appLock.endExternalPick();
    }

    if (selected != null) {
      final path = selected.path;
      if (path != null) {
        final file = File(path);
        try {
          if (!selected.name.toLowerCase().endsWith('.kbudget')) {
            throw const FormatException('Selecione um arquivo .kbudget.');
          }
          if (await file.length() > BackupCrypto.maxBackupBytesLimit) {
            throw const BackupSecurityException(
              'O backup excede o limite de 200 MB.',
            );
          }
          final bytes = await file.readAsBytes();
          if (!mounted) return;
          widget.onFileSelected(bytes, selected.name);
        } on FormatException catch (error) {
          if (mounted) SnackbarService.showError(context, error.message);
        } on BackupSecurityException catch (error) {
          if (mounted) SnackbarService.showError(context, error.message);
        } catch (_) {
          if (mounted) {
            SnackbarService.showError(
              context,
              'Não foi possível abrir o backup. Tente novamente.',
            );
          }
        }
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _restoreLegacyKeyController.clear();
      _revealedRestorePasswords.clear();
      if (!_isRestoring) {
        _importPlan = null;
        _legacyPasswordsReviewed = false;
      }
      if (mounted) setState(() {});
    }
  }

  Future<void> _handlePreviewRestore() async {
    final bytes = widget.bytes;
    if (bytes == null || !_formKey.currentState!.validate()) return;
    final password = _restorePassController.text;

    final restoreService = ref.read(restoreServiceProvider)();
    if (restoreService == null) {
      SnackbarService.showError(context, 'Usuário não autenticado.');
      return;
    }

    setState(() {
      _isPreviewing = true;
      _importPlan = null;
      _legacyPasswordsReviewed = false;
      _revealedRestorePasswords.clear();
    });

    try {
      final result = await restoreService.previewRestore(
        backupBytes: bytes,
        password: password,
        legacyKey: _restoreLegacyKeyController.text,
      );
      _restoreLegacyKeyController.clear();

      if (mounted) {
        setState(() {
          _isPreviewing = false;
        });

        if (result.isSuccess && result.data != null) {
          setState(() {
            _importPlan = result.data;
          });
        } else {
          SnackbarService.showError(
            context,
            result.safeError ?? 'Falha ao analisar arquivo de backup.',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isPreviewing = false;
        });
        SnackbarService.showError(
          context,
          'Não foi possível analisar o backup. Verifique o arquivo e tente novamente.',
        );
      }
    }
  }

  Future<void> _handleExecuteRestore() async {
    if (_importPlan == null || !_importPlan!.canExecute) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmar Restauração'),
        content: Text(
          'Deseja restaurar ${_importPlan!.willWriteCount} registros e ${_importPlan!.attachmentsToUploadCount} anexos?\n\n'
          'Os dados idênticos já existentes serão preservados.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Restaurar Agora'),
          ),
        ],
      ),
      animationStyle: AppAnimations.routeStyle(context),
    );

    if (confirmed != true) return;

    final restoreService = ref.read(restoreServiceProvider)();
    if (restoreService == null || !mounted) return;

    setState(() {
      _isRestoring = true;
      _restoreProgressStatus = 'Preparando restauração...';
      _restoreProgressValue = 0.0;
    });

    try {
      final result = await restoreService.executeRestore(
        plan: _importPlan!,
        legacyPasswordsReviewed: _legacyPasswordsReviewed,
        backupBytes: widget.bytes!,
        password: _restorePassController.text,
        onProgress: (status, progress) {
          if (mounted) {
            setState(() {
              _restoreProgressStatus = status;
              _restoreProgressValue = progress;
            });
          }
        },
      );

      if (mounted) {
        setState(() {
          _isRestoring = false;
        });

        if (result.isSuccess && result.data != null) {
          final summary = result.data!;
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Restauração Concluída'),
              content: Text(
                'Criados: ${summary.createdCount}\n'
                'Substituídos: ${summary.replacedCount}\n'
                'Ignorados (idênticos): ${summary.skippedCount}\n'
                'Anexos enviados: ${summary.uploadedAttachmentsCount}',
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).pop();
                  },
                  child: const Text('OK'),
                ),
              ],
            ),
            animationStyle: AppAnimations.routeStyle(context),
          );
        } else {
          SnackbarService.showError(
            context,
            result.safeError ?? 'Restauração não foi concluída totalmente.',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isRestoring = false;
        });
        SnackbarService.showError(
          context,
          'Não foi possível concluir a restauração. Tente novamente.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return PopScope(
      canPop: !_isRestoring,
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Text(
            'Informe a senha usada para criar o arquivo selecionado, seja ele manual ou automático.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            padding: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Arquivo Selecionado',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    widget.fileName ?? 'Nenhum arquivo selecionado',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: widget.fileName != null
                          ? Theme.of(context).colorScheme.onSurface
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.folder_open),
                    label: const Text('Escolher Arquivo .kbudget'),
                    onPressed: _pickRestoreFile,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Form(
            key: _formKey,
            child: AppTextField(
              controller: _restorePassController,
              label: 'Senha de Descriptografia do Backup',
              obscureText: _obscureRestorePass,
              autocorrect: false,
              enableSuggestions: false,
              prefixIcon: Icons.lock_outline,
              validator: (value) => (value ?? '').isEmpty
                  ? 'Informe a senha de proteção do arquivo de backup.'
                  : null,
              suffixIcon: IconButton(
                tooltip: _obscureRestorePass
                    ? 'Mostrar senha'
                    : 'Ocultar senha',
                icon: Icon(
                  _obscureRestorePass ? Icons.visibility_off : Icons.visibility,
                ),
                onPressed: () {
                  setState(() {
                    _obscureRestorePass = !_obscureRestorePass;
                  });
                },
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ExpansionTile(
            title: const Text('Recuperar senhas de um backup legado'),
            subtitle: const Text(
              'Somente quando o arquivo contém senhas na chave antiga',
            ),
            children: [
              TextField(
                controller: _restoreLegacyKeyController,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                enableIMEPersonalizedLearning: false,
                decoration: const InputDecoration(
                  labelText: 'Chave legada',
                  helperText: 'O valor de 32 caracteres será usado apenas nesta análise.',
                  helperMaxLines: 2,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'Analisar Arquivo (Prévia Segura)',
            icon: Icons.preview,
            isLoading: _isPreviewing,
            isFullWidth: true,
            onPressed: _isPreviewing || widget.bytes == null
                ? null
                : _handlePreviewRestore,
          ),
          if (_importPlan != null) ...[
            const SizedBox(height: AppSpacing.lg),
            RestorePlanCard(
              plan: _importPlan!,
              revealed: _revealedRestorePasswords,
              legacyReviewed: _legacyPasswordsReviewed,
              isRestoring: _isRestoring,
              progressStatus: _restoreProgressStatus,
              progressValue: _restoreProgressValue,
              onResolutionChanged: (resolution) => setState(
                () => _importPlan!.setBulkConflictResolution(resolution),
              ),
              onToggleReveal: (key) => setState(() {
                if (!_revealedRestorePasswords.add(key)) {
                  _revealedRestorePasswords.remove(key);
                }
              }),
              onLegacyReviewedChanged: (value) =>
                  setState(() => _legacyPasswordsReviewed = value),
              onRestore: _handleExecuteRestore,
            ),
          ],
        ],
      ),
    );
  }
}
