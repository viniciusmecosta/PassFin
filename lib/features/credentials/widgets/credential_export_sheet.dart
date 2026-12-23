import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/design_system/widgets/app_confirm_dialog.dart';
import 'package:passfin/core/design_system/widgets/app_sheet.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';

Future<bool?> showCredentialExportSheet(BuildContext context) =>
    showAppSheet<bool>(
      context: context,
      builder: (ctx) => AppSheet(
        title: 'Exportar imagem',
        padding: EdgeInsets.zero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (dark, icon, label) in const [
              (false, Icons.light_mode_outlined, 'Exportar com fundo claro'),
              (true, Icons.dark_mode_outlined, 'Exportar com fundo escuro'),
            ])
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                ),
                leading: Icon(icon),
                title: Text(label),
                onTap: () => Navigator.pop(ctx, dark),
              ),
          ],
        ),
      ),
    );

Future<bool> confirmSensitiveExport(
  BuildContext context, {
  required String title,
  required String message,
}) => showAppConfirmDialog(
  context,
  title: title,
  message: message,
  confirmLabel: 'Continuar',
);
