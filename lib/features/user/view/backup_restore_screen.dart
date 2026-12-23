import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/core/design_system/widgets/app_card.dart';
import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:passfin/app/widgets/responsive_center.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/design_system/widgets/app_text_field.dart';
import 'package:passfin/core/import_export/backup_crypto.dart';
import 'package:passfin/core/import_export/backup_service.dart';
import 'package:passfin/core/import_export/automatic_backup_service.dart';
import 'package:passfin/core/import_export/import_plan.dart';
import 'package:passfin/core/import_export/raw_storage.dart';
import 'package:passfin/core/import_export/restore_service.dart';
import 'package:passfin/core/operations/session_context.dart';
import 'package:passfin/core/services/drive_service.dart';
import 'package:passfin/core/security/vault_session.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:share_plus/share_plus.dart';

class BackupRestoreScreen extends ConsumerStatefulWidget {
  final int initialTab;

  const BackupRestoreScreen({super.key, this.initialTab = 0});

  @override
  ConsumerState<BackupRestoreScreen> createState() =>
      _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends ConsumerState<BackupRestoreScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late TabController _tabController;

  final _createPassController = TextEditingController();
  final _createConfirmPassController = TextEditingController();
  bool _obscureCreatePass = true;
  bool _isCreatingBackup = false;
  String _createProgressStatus = '';
  double _createProgressValue = 0.0;
  BackupResultData? _lastBackupResult;
  final AutomaticBackupService _automaticBackupService =
      AutomaticBackupService();
  final TextEditingController _automaticPasswordController =
      TextEditingController();
  AutomaticBackupSettings? _automaticSettings;
  List<AutomaticBackupFile> _automaticHistory = [];
  AutomaticBackupInterval _automaticInterval = AutomaticBackupInterval.off;
  int _automaticRetention = 7;
  bool _isSavingAutomaticBackup = false;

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

  final _restorePassController = TextEditingController();
  final _restoreLegacyKeyController = TextEditingController();
  bool _legacyPasswordsReviewed = false;
  final _revealedRestorePasswords = <String>{};
  bool _obscureRestorePass = true;
  bool _isPreviewing = false;
  bool _isRestoring = false;
  String _restoreProgressStatus = '';
  double _restoreProgressValue = 0.0;
  Uint8List? _selectedRestoreBytes;
  String? _selectedRestoreFileName;
  ImportPlan? _importPlan;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tabController = TabController(
      length: 3,
      initialIndex: widget.initialTab.clamp(0, 2),
      vsync: this,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAutomaticBackup());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabController.dispose();
    _createPassController.dispose();
    _createConfirmPassController.dispose();
    _restorePassController.dispose();
    _restoreLegacyKeyController.dispose();
    _automaticPasswordController.dispose();
    super.dispose();
  }

  Future<void> _loadAutomaticBackup() async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;
    final settings = await _automaticBackupService.readSettings(userId);
    final history = await _automaticBackupService.listLocalHistory(userId);
    if (!mounted) return;
    setState(() {
      _automaticSettings = settings;
      _automaticHistory = history;
      _automaticInterval = settings.interval;
      _automaticRetention = settings.retention;
    });
  }

  Future<void> _saveAutomaticBackup({bool force = false}) async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;
    setState(() => _isSavingAutomaticBackup = true);
    try {
      if (force && _automaticInterval == AutomaticBackupInterval.off) {
        throw ArgumentError('Ative o backup automático para criar uma cópia.');
      }
      await _automaticBackupService.saveSettings(
        userId: userId,
        interval: _automaticInterval,
        retention: _automaticRetention,
        password: _automaticPasswordController.text.isEmpty
            ? null
            : _automaticPasswordController.text,
      );
      _automaticPasswordController.clear();
      AutomaticBackupRunStatus? result;
      if (force) {
        result = await _automaticBackupService.runDetailed(userId, force: true);
      }
      await _loadAutomaticBackup();
      if (mounted) {
        if (!force) {
          SnackbarService.showSuccess(
            context,
            'Configuração de backup atualizada.',
          );
        } else if (result == AutomaticBackupRunStatus.completed) {
          SnackbarService.showSuccess(context, 'Cópia enviada ao Drive.');
        } else {
          final message = switch (result) {
            AutomaticBackupRunStatus.authorizationRequired =>
              'Conecte o Google Drive nos Ajustes e tente enviar o backup novamente.',
            AutomaticBackupRunStatus.alreadyRunning =>
              'Já há uma cópia em andamento. Aguarde a conclusão.',
            AutomaticBackupRunStatus.passwordMissing =>
              'Salve uma senha para o backup automático antes de continuar.',
            AutomaticBackupRunStatus.incomplete =>
              _automaticSettings?.lastError ??
                  'A cópia ficou incompleta. Verifique os anexos e tente novamente.',
            AutomaticBackupRunStatus.localCopyPending =>
              'Cópia local concluída; o envio ao Drive ficou pendente. Tente novamente.',
            AutomaticBackupRunStatus.accountChanged =>
              'A conta mudou durante a operação. Entre novamente e tente outra vez.',
            AutomaticBackupRunStatus.failed =>
              _automaticSettings?.lastError ??
                  'Falha ao criar ou enviar a cópia. Tente novamente.',
            AutomaticBackupRunStatus.notDue =>
              'Não foi possível iniciar a cópia. Confira a configuração e tente novamente.',
            AutomaticBackupRunStatus.completed => 'Cópia enviada ao Drive.',
            null => 'Não foi possível iniciar a cópia. Tente novamente.',
          };
          SnackbarService.showError(context, message);
        }
      }
    } on ArgumentError catch (error) {
      if (mounted) {
        SnackbarService.showError(
          context,
          error.message?.toString() ?? 'Configuração inválida.',
        );
      }
    } catch (_) {
      if (mounted) {
        SnackbarService.showError(
          context,
          'Não foi possível configurar o backup automático.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingAutomaticBackup = false);
    }
  }

  Future<void> _selectAutomaticBackup(AutomaticBackupFile item) async {
    if (await item.file.length() > BackupCrypto.maxBackupBytesLimit) {
      if (mounted) {
        SnackbarService.showError(
          context,
          'O backup excede o limite de 200 MB.',
        );
      }
      return;
    }
    final bytes = await item.file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _selectedRestoreBytes = bytes;
      _selectedRestoreFileName = item.file.uri.pathSegments.last;
      _importPlan = null;
    });
    _tabController.animateTo(2);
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
    final password = _createPassController.text;
    final confirmPassword = _createConfirmPassController.text;

    if (password.length < 6) {
      SnackbarService.showError(
        context,
        'A senha de proteção deve conter no mínimo 6 caracteres.',
      );
      return;
    }

    if (password != confirmPassword) {
      SnackbarService.showError(
        context,
        'A confirmação de senha não coincide com a senha informada.',
      );
      return;
    }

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

  Future<void> _shareBackupFile() async {
    if (_lastBackupResult?.localFile != null) {
      final file = _lastBackupResult!.localFile!;
      final params = ShareParams(
        files: [XFile(file.path)],
        text: 'Backup PassFin (.kbudget)',
      );
      await SharePlus.instance.share(params);
    }
  }

  Future<void> _uploadBackupToDrive() async {
    if (_lastBackupResult?.localFile == null) return;
    try {
      final driveService = DriveService();
      final res = await driveService.uploadFile(
        _lastBackupResult!.localFile!,
        (p0, p1) {},
        isBackup: true,
      );
      if (mounted) {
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
      }
    } on DriveAuthorizationCancelled {
      return;
    } catch (e) {
      if (mounted) {
        SnackbarService.showError(
          context,
          'Não foi possível enviar o backup. Tente novamente.',
        );
      }
    }
  }

  Future<void> _pickRestoreFile() async {
    final selected = await FilePicker.pickFile(type: FileType.any);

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
          setState(() {
            _selectedRestoreBytes = bytes;
            _selectedRestoreFileName = selected.name;
            _importPlan = null;
          });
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
    if (_selectedRestoreBytes == null) {
      SnackbarService.showError(
        context,
        'Selecione um arquivo .kbudget para restauração.',
      );
      return;
    }

    final password = _restorePassController.text;
    if (password.isEmpty) {
      SnackbarService.showError(
        context,
        'Informe a senha de proteção do arquivo de backup.',
      );
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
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
      final sessionContext = SessionContext(
        userId: user.uid,
        sessionGeneration: 1,
      );
      final rawStorage = FirestoreRawStorage();
      final restoreService = RestoreService(
        rawReader: rawStorage,
        rawWriter: rawStorage,
        sessionContext: sessionContext,
        encryptionService: ref.read(vaultSessionProvider).isReady
            ? ref.read(vaultSessionProvider).encryption
            : null,
        driveService: DriveService(),
      );

      final result = await restoreService.previewRestore(
        backupBytes: _selectedRestoreBytes!,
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

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() {
      _isRestoring = true;
      _restoreProgressStatus = 'Preparando restauração...';
      _restoreProgressValue = 0.0;
    });

    try {
      final sessionContext = SessionContext(
        userId: user.uid,
        sessionGeneration: 1,
      );
      final rawStorage = FirestoreRawStorage();
      final restoreService = RestoreService(
        rawReader: rawStorage,
        rawWriter: rawStorage,
        sessionContext: sessionContext,
        encryptionService: ref.read(vaultSessionProvider).isReady
            ? ref.read(vaultSessionProvider).encryption
            : null,
        driveService: DriveService(),
      );

      final result = await restoreService.executeRestore(
        plan: _importPlan!,
        legacyPasswordsReviewed: _legacyPasswordsReviewed,
        backupBytes: _selectedRestoreBytes!,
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
    return AppPageScaffold(
      appBar: AppBar(
        title: const Text('Backups'),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Manual'),
            Tab(text: 'Automático'),
            Tab(text: 'Restaurar'),
          ],
        ),
      ),
      body: ResponsiveCenter(
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildCreateBackupTab(),
            _buildAutomaticBackupTab(),
            _buildRestoreBackupTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildAutomaticBackupCard() {
    final theme = Theme.of(context);
    String formatDate(DateTime? value) => value == null
        ? 'Nenhuma cópia concluída'
        : DateFormat('dd/MM/yyyy HH:mm', 'pt_BR').format(value.toLocal());

    return AppCard(
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Backup automático', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Cria uma cópia criptografada quando o aplicativo estiver aberto e desbloqueado. O envio ao Drive é retomado quando houver acesso autorizado.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<AutomaticBackupInterval>(
              key: ValueKey(_automaticInterval),
              initialValue: _automaticInterval,
              decoration: const InputDecoration(labelText: 'Periodicidade'),
              items: const [
                DropdownMenuItem(
                  value: AutomaticBackupInterval.off,
                  child: Text('Desativado'),
                ),
                DropdownMenuItem(
                  value: AutomaticBackupInterval.daily,
                  child: Text('Diário'),
                ),
                DropdownMenuItem(
                  value: AutomaticBackupInterval.weekly,
                  child: Text('Semanal'),
                ),
              ],
              onChanged: _isSavingAutomaticBackup
                  ? null
                  : (value) => setState(
                      () => _automaticInterval =
                          value ?? AutomaticBackupInterval.off,
                    ),
            ),
            if (_automaticInterval != AutomaticBackupInterval.off) ...[
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<int>(
                key: ValueKey(_automaticRetention),
                initialValue: _automaticRetention,
                decoration: const InputDecoration(labelText: 'Cópias mantidas'),
                items: const [
                  DropdownMenuItem(value: 3, child: Text('3 cópias')),
                  DropdownMenuItem(value: 7, child: Text('7 cópias')),
                  DropdownMenuItem(value: 14, child: Text('14 cópias')),
                ],
                onChanged: _isSavingAutomaticBackup
                    ? null
                    : (value) =>
                          setState(() => _automaticRetention = value ?? 7),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppTextField(
                controller: _automaticPasswordController,
                label:
                    _automaticSettings?.interval == AutomaticBackupInterval.off
                    ? 'Senha do backup automático'
                    : 'Nova senha (deixe em branco para manter)',
                obscureText: true,
                prefixIcon: Icons.lock_outline,
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Salvar configuração',
              isFullWidth: true,
              isLoading: _isSavingAutomaticBackup,
              onPressed: _isSavingAutomaticBackup
                  ? null
                  : () => _saveAutomaticBackup(),
            ),
            if ((_automaticSettings?.interval ?? AutomaticBackupInterval.off) !=
                AutomaticBackupInterval.off) ...[
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: _isSavingAutomaticBackup
                    ? null
                    : () => _saveAutomaticBackup(force: true),
                icon: const Icon(Icons.backup_outlined),
                label: const Text('Iniciar backup'),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Text(
              'Última cópia local: ${formatDate(_automaticSettings?.lastLocalCompletion)}',
              style: theme.textTheme.bodySmall,
            ),
            Text(
              'Último envio ao Drive: ${formatDate(_automaticSettings?.lastDriveCompletion)}',
              style: theme.textTheme.bodySmall,
            ),
            if (_automaticSettings?.lastError != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                _automaticSettings!.lastError!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            if (_automaticHistory.isNotEmpty) ...[
              const Divider(height: AppSpacing.xl),
              Text('Histórico local', style: theme.textTheme.titleSmall),
              ..._automaticHistory.map(
                (item) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(formatDate(item.modifiedAt)),
                  subtitle: Text(
                    '${(item.sizeBytes / 1024).toStringAsFixed(1)} KB',
                  ),
                  trailing: const Icon(Icons.settings_backup_restore_rounded),
                  onTap: () => _selectAutomaticBackup(item),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAutomaticBackupTab() {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text(
          'Cópias automáticas',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Defina uma senha para proteger as cópias periódicas. Ela fica salva com segurança neste dispositivo. Para restaurar uma cópia, informe a senha usada quando ela foi criada.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.md),
        _buildAutomaticBackupCard(),
      ],
    );
  }

  Widget _buildCreateBackupTab() {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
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
          prefixIcon: Icons.lock_outline,
          suffixIcon: IconButton(
            icon: Icon(
              _obscureCreatePass ? Icons.visibility_off : Icons.visibility,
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
          prefixIcon: Icons.lock_reset,
        ),
        const SizedBox(height: AppSpacing.lg),
        if (_isCreatingBackup) ...[
          LinearProgressIndicator(value: _createProgressValue),
          const SizedBox(height: AppSpacing.xs),
          Text(
            _createProgressStatus,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        AppButton(
          label: 'Gerar Pacote de Backup (.kbudget)',
          icon: Icons.lock,
          isLoading: _isCreatingBackup,
          isFullWidth: true,
          onPressed: _isCreatingBackup ? null : _handleCreateBackup,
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
                      const Icon(Icons.check_circle, color: Colors.green),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        'Backup Gerado com Sucesso',
                        style: Theme.of(context).textTheme.titleMedium,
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
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.share),
                          label: const Text('Compartilhar'),
                          onPressed: _shareBackupFile,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.cloud_upload),
                          label: const Text('Salvar no Drive'),
                          onPressed: _uploadBackupToDrive,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildRestoreBackupTab() {
    return ListView(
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
                  _selectedRestoreFileName ?? 'Nenhum arquivo selecionado',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: _selectedRestoreFileName != null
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
        AppTextField(
          controller: _restorePassController,
          label: 'Senha de Descriptografia do Backup',
          obscureText: _obscureRestorePass,
          prefixIcon: Icons.lock_outline,
          suffixIcon: IconButton(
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
                helperText:
                    'O valor de 32 caracteres será usado apenas nesta análise.',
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
          onPressed: _isPreviewing || _selectedRestoreBytes == null
              ? null
              : _handlePreviewRestore,
        ),
        if (_importPlan != null) ...[
          const SizedBox(height: AppSpacing.lg),
          _buildPlanPreviewCard(_importPlan!),
        ],
      ],
    );
  }

  Widget _buildPlanPreviewCard(ImportPlan plan) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  plan.isUidMatched ? Icons.verified_user : Icons.error_outline,
                  color: plan.isUidMatched ? Colors.green : Colors.red,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    plan.isUidMatched
                        ? 'Conta compatível com o backup'
                        : 'Backup pertence a outra conta (${plan.originUid})',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: plan.isUidMatched ? Colors.green : Colors.red,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(
                  avatar: const Icon(
                    Icons.add_circle,
                    color: Colors.green,
                    size: 18,
                  ),
                  label: Text('Criar: ${plan.createCount}'),
                ),
                Chip(
                  avatar: const Icon(Icons.check, color: Colors.grey, size: 18),
                  label: Text('Idênticos: ${plan.skipCount}'),
                ),
                Chip(
                  avatar: const Icon(
                    Icons.warning_amber,
                    color: Colors.orange,
                    size: 18,
                  ),
                  label: Text('Conflitos: ${plan.conflictCount}'),
                ),
                Chip(
                  avatar: const Icon(
                    Icons.attach_file,
                    color: Colors.blue,
                    size: 18,
                  ),
                  label: Text('Anexos: ${plan.attachmentsToUploadCount}'),
                ),
              ],
            ),
            if (plan.conflictCount > 0) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'Política de Resolução de Conflitos:',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.xs),
              SegmentedButton<ConflictResolution>(
                segments: const [
                  ButtonSegment(
                    value: ConflictResolution.keepTarget,
                    label: Text('Manter Atual (Padrão)'),
                    icon: Icon(Icons.shield_outlined),
                  ),
                  ButtonSegment(
                    value: ConflictResolution.replaceWithSource,
                    label: Text('Substituir pelo Backup'),
                    icon: Icon(Icons.file_download),
                  ),
                ],
                selected: {
                  plan.items
                      .firstWhere((i) => i.action == ImportAction.conflict)
                      .resolution,
                },
                onSelectionChanged: (newSelection) {
                  setState(() {
                    plan.setBulkConflictResolution(newSelection.first);
                  });
                },
              ),
            ],
            if (plan.orphans.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              ExpansionTile(
                title: Text(
                  'Vínculos Órfãos Detectados (${plan.orphans.length})',
                  style: const TextStyle(fontSize: 13, color: Colors.orange),
                ),
                children: plan.orphans
                    .map(
                      (o) => ListTile(
                        dense: true,
                        title: Text(o, style: const TextStyle(fontSize: 12)),
                      ),
                    )
                    .toList(),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            if (_isRestoring) ...[
              LinearProgressIndicator(value: _restoreProgressValue),
              const SizedBox(height: AppSpacing.xs),
              Text(
                _restoreProgressStatus,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (plan.requiresLegacyPasswordReview) ...[
              Text(
                'Confira as senhas recuperadas com a chave antiga antes de restaurar.',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              for (final item in plan.items)
                if (item.collection == 'credentials' &&
                    item.portablePassword != null)
                  ListTile(
                    title: Text(
                      item.sourceData['location']?.toString() ?? 'Credencial',
                    ),
                    subtitle: Text(
                      _revealedRestorePasswords.contains(item.documentId)
                          ? item.portablePassword!
                          : '••••••••••••',
                    ),
                    trailing: IconButton(
                      tooltip: 'Conferir senha',
                      icon: const Icon(Icons.visibility_outlined),
                      onPressed: () => setState(() {
                        if (!_revealedRestorePasswords.add(item.documentId)) {
                          _revealedRestorePasswords.remove(item.documentId);
                        }
                      }),
                    ),
                  ),
              for (final item in plan.items)
                if (item.portablePasswords != null)
                  for (final password in item.portablePasswords!.entries)
                    ListTile(
                      title: Text('Lixeira · ${password.key}'),
                      subtitle: Text(
                        _revealedRestorePasswords.contains(
                              '${item.documentId}/${password.key}',
                            )
                            ? password.value
                            : '••••••••••••',
                      ),
                      trailing: IconButton(
                        tooltip: 'Conferir senha',
                        icon: const Icon(Icons.visibility_outlined),
                        onPressed: () => setState(() {
                          final key = '${item.documentId}/${password.key}';
                          if (!_revealedRestorePasswords.add(key)) {
                            _revealedRestorePasswords.remove(key);
                          }
                        }),
                      ),
                    ),
              CheckboxListTile(
                value: _legacyPasswordsReviewed,
                onChanged: (value) =>
                    setState(() => _legacyPasswordsReviewed = value ?? false),
                title: const Text(
                  'Conferi as senhas recuperadas com a chave antiga.',
                ),
              ),
            ],
            AppButton(
              label: 'Confirmar e Restaurar Dados',
              icon: Icons.restore,
              isLoading: _isRestoring,
              isFullWidth: true,
              onPressed:
                  !plan.canExecute ||
                      _isRestoring ||
                      (plan.requiresLegacyPasswordReview &&
                          !_legacyPasswordsReviewed)
                  ? null
                  : _handleExecuteRestore,
            ),
          ],
        ),
      ),
    );
  }
}
