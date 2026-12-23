import 'package:auto_size_text/auto_size_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:passfin/app/config/app_theme.dart';
import 'package:passfin/app/utils/navigation_utils.dart';
import 'package:passfin/app/widgets/stored_image.dart';
import 'package:passfin/core/design_system/widgets/app_card.dart';
import 'package:passfin/core/design_system/theme/app_semantic_colors.dart';
import 'package:passfin/core/design_system/borders/app_borders.dart';
import 'package:passfin/core/models/supplier_model.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/suppliers/view/supplier_detail_screen.dart';
import 'package:url_launcher/url_launcher.dart';

class SupplierListTile extends ConsumerWidget {
  final Supplier supplier;
  final VoidCallback? onTap;
  final bool selected;

  const SupplierListTile({
    super.key,
    required this.supplier,
    this.onTap,
    this.selected = false,
  });

  void _launchWhatsApp(BuildContext context, String phone) async {
    final sanitizedPhone = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final whatsappUrl = "https://wa.me/55$sanitizedPhone";
    final uri = Uri.parse(whatsappUrl);

    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (context.mounted) {
        SnackbarService.showError(
          context,
          'Não foi possível abrir o WhatsApp.',
        );
      }
    }
  }

  void _launchEmail(BuildContext context, String email) async {
    final emailUrl = 'mailto:$email';
    final uri = Uri.parse(emailUrl);

    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (context.mounted) {
        SnackbarService.showError(
          context,
          'Não foi possível abrir o app de e-mail.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final photoPath = supplier.photoPath;
    String subtitleText;
    if (supplier.representativeName != null &&
        supplier.representativeName!.isNotEmpty) {
      subtitleText = supplier.representativeName!;
    } else if (supplier.phoneNumber != null &&
        supplier.phoneNumber!.isNotEmpty) {
      subtitleText = supplier.phoneNumber!;
    } else if (supplier.email != null && supplier.email!.isNotEmpty) {
      subtitleText = supplier.email!;
    } else {
      subtitleText = 'Sem contato';
    }

    return Semantics(
      selected: selected,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppTheme.spaceS),
        decoration: selected
            ? BoxDecoration(
                border: Border.all(color: theme.colorScheme.primary, width: 2),
                borderRadius: AppBorders.borderRadiusL,
              )
            : null,
        child: AppCard(
          onTap:
              onTap ??
              () {
                NavigationUtils.push(
                  context,
                  SupplierDetailScreen(supplier: supplier),
                );
              },
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: theme.colorScheme.tertiary.withAlpha(
                  (255 * 0.15).round(),
                ),
                child: ClipOval(
                  child: StoredImage(
                    source: photoPath,
                    size: 48,
                    fallback: Icon(
                      Icons.store_outlined,
                      color: theme.colorScheme.tertiary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppTheme.spaceM),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AutoSizeText(
                      supplier.name,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface,
                      ),
                      maxLines: 1,
                      minFontSize: 14,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitleText,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withAlpha(
                          (255 * 0.6).round(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (supplier.phoneNumber != null &&
                  supplier.phoneNumber!.isNotEmpty)
                IconButton(
                  icon: FaIcon(
                    FontAwesomeIcons.whatsapp,
                    color:
                        (theme.extension<AppSemanticColors>() ??
                                (theme.brightness == Brightness.dark
                                    ? AppSemanticColors.dark()
                                    : AppSemanticColors.light()))
                            .onSuccessContainer,
                  ),
                  tooltip: 'Abrir WhatsApp de ${supplier.name}',
                  onPressed: () =>
                      _launchWhatsApp(context, supplier.phoneNumber!),
                ),
              if (supplier.email != null && supplier.email!.isNotEmpty)
                IconButton(
                  icon: Icon(
                    Icons.email_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  tooltip: 'Enviar e-mail para ${supplier.name}',
                  onPressed: () => _launchEmail(context, supplier.email!),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
