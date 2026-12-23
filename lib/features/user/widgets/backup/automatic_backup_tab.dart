import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/design_system/widgets/app_card.dart';
import 'package:passfin/core/design_system/widgets/app_text_field.dart';
import 'package:passfin/core/import_export/automatic_backup_service.dart';
import 'package:passfin/core/services/snackbar_service.dart';

class AutomaticBackupTab extends StatefulWidget {
  final ValueChanged<AutomaticBackupFile> onSelectBackup;

  const AutomaticBackupTab({super.key, required this.onSelectBackup});

  @override
  State<AutomaticBackupTab> createState() => _AutomaticBackupTabState();
}

class _AutomaticBackupTabState extends State<AutomaticBackupTab>
    with AutomaticKeepAliveClientMixin {
  final _formKey = GlobalKey<FormState>();
  final AutomaticBackupService _automaticBackupService =
      AutomaticBackupService();
  final _automaticPasswordController = TextEditingController();
  AutomaticBackupSettings? _automaticSettings;
  List<AutomaticBackupFile> _automaticHistory = [];
  AutomaticBackupInterval _automaticInterval = AutomaticBackupInterval.off;
  int _automaticRetention = 7;
  bool _isSavingAutomaticBackup = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAutomaticBackup());
  }

  @override
  void dispose() {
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
    if (_formKey.currentState?.validate() == false) return;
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
            AutomaticBackupRunStatus.authorizationRequired => 'Conecte o Google Drive nos Ajustes e tente enviar o backup novamente.',
            AutomaticBackupRunStatus.alreadyRunning =>
              'Já há uma cópia em andamento. Aguarde a conclusão.',
            AutomaticBackupRunStatus.passwordMissing =>
              'Salve uma senha para o backup automático antes de continuar.',
            AutomaticBackupRunStatus.incomplete =>
              _automaticSettings?.lastError ?? 'A cópia ficou incompleta. Verifique os anexos e tente novamente.',
            AutomaticBackupRunStatus.localCopyPending => 'Cópia local concluída; o envio ao Drive ficou pendente. Tente novamente.',
            AutomaticBackupRunStatus.accountChanged => 'A conta mudou durante a operação. Entre novamente e tente outra vez.',
            AutomaticBackupRunStatus.failed =>
              _automaticSettings?.lastError ??
                  'Falha ao criar ou enviar a cópia. Tente novamente.',
            AutomaticBackupRunStatus.notDue => 'Não foi possível iniciar a cópia. Confira a configuração e tente novamente.',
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
                autocorrect: false,
                enableSuggestions: false,
                validator: (value) =>
                    value != null && value.isNotEmpty && value.length < 6
                    ? 'A senha deve ter pelo menos 6 caracteres.'
                    : null,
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
                  onTap: () => widget.onSelectBackup(item),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Form(
      key: _formKey,
      child: ListView(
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
      ),
    );
  }
}
