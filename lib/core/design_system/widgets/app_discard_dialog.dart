import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/design_system/widgets/app_confirm_dialog.dart';

Future<bool> confirmDiscardChanges(BuildContext context) =>
    showAppConfirmDialog(
      context,
      title: 'Descartar alterações?',
      message: 'Você tem alterações não salvas. Deseja sair sem salvar?',
      cancelLabel: 'Continuar editando',
      confirmLabel: 'Descartar',
      destructive: true,
    );
