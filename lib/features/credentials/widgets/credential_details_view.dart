import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_card.dart';
import 'package:passfin/core/design_system/widgets/app_status_badge.dart';
import 'package:passfin/core/services/sensitive_clipboard.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/credentials/widgets/credential_ticket.dart';

class CredentialDetailsView extends StatelessWidget {
  final String? logoPath;
  final String? folderName;
  final String location;
  final String login;
  final String password;
  final String email;
  final String phone;
  final String notes;
  final bool isPasswordVisible;
  final bool decryptionError;
  final bool canResetPassword;
  final VoidCallback onTogglePassword;
  final VoidCallback onResetPassword;

  const CredentialDetailsView({
    super.key,
    required this.logoPath,
    required this.folderName,
    required this.location,
    required this.login,
    required this.password,
    required this.email,
    required this.phone,
    required this.notes,
    required this.isPasswordVisible,
    required this.decryptionError,
    required this.canResetPassword,
    required this.onTogglePassword,
    required this.onResetPassword,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasComplements =
        email.trim().isNotEmpty ||
        phone.replaceAll(RegExp(r'[^0-9]'), '').isNotEmpty ||
        notes.trim().isNotEmpty;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Column(
              children: [
                CredentialLogo(logoPath: logoPath),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  location.trim(),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onSurface,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (folderName != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  AppStatusBadge(
                    label: folderName!,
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
                value: location.trim(),
              ),
              Divider(
                height: 1,
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
              ),
              _buildDetailRow(
                context: context,
                icon: Icons.person_outline,
                label: 'Login / Usuário',
                value: login.trim(),
                onCopy: () {
                  Clipboard.setData(ClipboardData(text: login.trim()));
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
              if (decryptionError)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Row(
                    children: [
                      Icon(
                        canResetPassword ? Icons.lock_reset : Icons.lock_clock,
                        color: theme.colorScheme.error,
                        size: 28,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              canResetPassword
                                  ? 'Erro de descriptografia'
                                  : 'Senha indisponível',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.error,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              canResetPassword
                                  ? 'Não foi possível descriptografar esta senha com a chave atual.'
                                  : 'A proteção do cofre ainda não está disponível.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (canResetPassword)
                        TextButton(
                          onPressed: onResetPassword,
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
                              label: isPasswordVisible
                                  ? 'Senha visível'
                                  : 'Senha oculta',
                              child: Text(
                                isPasswordVisible ? password : '••••••••••••',
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: isPasswordVisible ? 0.5 : 2.0,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          isPasswordVisible
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                        tooltip: isPasswordVisible
                            ? 'Ocultar senha'
                            : 'Mostrar senha',
                        onPressed: onTogglePassword,
                      ),
                      IconButton(
                        icon: const Icon(Icons.copy_outlined),
                        tooltip: 'Copiar senha',
                        onPressed: () async {
                          await SensitiveClipboard.copyPassword(password);
                          if (!context.mounted) return;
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
                if (email.trim().isNotEmpty) ...[
                  _buildDetailRow(
                    context: context,
                    icon: Icons.email_outlined,
                    label: 'E-mail',
                    value: email.trim(),
                    onCopy: () {
                      Clipboard.setData(ClipboardData(text: email.trim()));
                      HapticFeedback.lightImpact();
                      SnackbarService.showSuccess(context, 'E-mail copiado!');
                    },
                    copyTooltip: 'Copiar e-mail',
                  ),
                ],
                if (phone.replaceAll(RegExp(r'[^0-9]'), '').isNotEmpty) ...[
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
                    value: phone.trim(),
                    onCopy: () {
                      Clipboard.setData(ClipboardData(text: phone.trim()));
                      HapticFeedback.lightImpact();
                      SnackbarService.showSuccess(context, 'Telefone copiado!');
                    },
                    copyTooltip: 'Copiar telefone',
                  ),
                ],
                if (notes.trim().isNotEmpty) ...[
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
                    value: notes.trim(),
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
