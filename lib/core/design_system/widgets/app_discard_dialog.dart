import 'package:material_ui/material_ui.dart';
import 'package:passfin/app/utils/app_animations.dart';

Future<bool> confirmDiscardChanges(BuildContext context) async {
  final discard = await showDialog<bool>(
    context: context,
    animationStyle: AppAnimations.routeStyle(context),
    builder: (context) => AlertDialog(
      title: const Text('Descartar alterações?'),
      content: const Text(
        'Você tem alterações não salvas. Deseja sair sem salvar?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Continuar editando'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          child: const Text('Descartar'),
        ),
      ],
    ),
  );
  return discard ?? false;
}
