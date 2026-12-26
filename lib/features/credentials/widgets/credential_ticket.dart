import 'package:material_ui/material_ui.dart';
import 'package:passfin/app/widgets/stored_image.dart';
import 'package:passfin/core/design_system/borders/app_borders.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/surfaces/app_surfaces.dart';

class CredentialLogo extends StatelessWidget {
  final String? logoPath;

  const CredentialLogo({super.key, required this.logoPath});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ClipRRect(
      borderRadius: AppBorders.borderRadiusL,
      child: StoredImage(
        source: logoPath,
        size: 56,
        fallback: ColoredBox(
          color: theme.colorScheme.primary.withValues(alpha: 0.1),
          child: Icon(
            Icons.lock_outline,
            color: theme.colorScheme.primary,
            size: 28,
          ),
        ),
      ),
    );
  }
}

class CredentialTicket extends StatelessWidget {
  final ThemeData theme;
  final String? logoPath;
  final String location;
  final String login;
  final String password;
  final String email;
  final String phone;
  final String notes;

  const CredentialTicket({
    super.key,
    required this.theme,
    required this.logoPath,
    required this.location,
    required this.login,
    required this.password,
    required this.email,
    required this.phone,
    required this.notes,
  });

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: theme,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Material(
          type: MaterialType.transparency,
          child: Builder(
            builder: (context) => Container(
              width: 400,
              padding: const EdgeInsets.all(AppSpacing.xxl),
              decoration: AppSurfaces.panel(context),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CredentialLogo(logoPath: logoPath),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          location.trim(),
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
                  if (login.trim().isNotEmpty)
                    _buildTicketRow(Icons.person, 'Login', login.trim(), theme),
                  if (password.trim().isNotEmpty)
                    _buildTicketRow(
                      Icons.vpn_key,
                      'Senha',
                      password.trim(),
                      theme,
                    ),
                  if (email.trim().isNotEmpty)
                    _buildTicketRow(Icons.email, 'E-mail', email.trim(), theme),
                  if (phone.replaceAll(RegExp(r'[^0-9]'), '').isNotEmpty)
                    _buildTicketRow(
                      Icons.phone,
                      'Telefone',
                      phone.trim(),
                      theme,
                    ),
                  if (notes.trim().isNotEmpty)
                    _buildTicketRow(
                      Icons.notes,
                      'Observações',
                      notes.trim(),
                      theme,
                    ),
                  const SizedBox(height: 16),
                  Center(
                    child: Text(
                      'GERADO VIA PASSFIN',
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
}
