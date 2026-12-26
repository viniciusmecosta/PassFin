import 'package:passfin/core/design_system/widgets/app_card.dart';
import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/design_system/widgets/app_feedback_panel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/app/widgets/stored_image.dart';
import 'package:passfin/features/credentials/viewmodel/credential_viewmodel.dart';

import 'package:passfin/features/suppliers/viewmodel/supplier_viewmodel.dart';

class SavedLogosScreen extends ConsumerWidget {
  final bool isForSuppliers;

  const SavedLogosScreen({super.key, this.isForSuppliers = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<String> rawLogos = isForSuppliers
        ? ref.watch(supplierViewModelProvider).userSupplierPhotos
        : ref.watch(credentialViewModelProvider).userCredentialLogos;

    final List<String> logos = rawLogos
        .where((p) => p.trim().isNotEmpty)
        .toSet()
        .toList();

    final theme = Theme.of(context);

    return AppPageScaffold(
      appBar: AppBar(title: const Text('Selecionar imagem salva')),
      body: AppAnimations.fadeInFromBottom(
        logos.isEmpty
            ? const AppFeedbackPanel(
                icon: Icons.image_not_supported_outlined,
                title: 'Nenhuma imagem salva',
                message: 'As imagens que você salva aparecem aqui.',
              )
            : GridView.builder(
                padding: const EdgeInsets.all(20.0),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  crossAxisSpacing: 20,
                  mainAxisSpacing: 20,
                ),
                itemCount: logos.length,
                itemBuilder: (context, index) {
                  final logoPath = logos[index];
                  return AppCard(
                    padding: const EdgeInsets.all(12),
                    onTap: () => Navigator.of(context).pop(logoPath),
                    child: Semantics(
                      label: 'Selecionar logo ${index + 1}',
                      image: true,
                      child: Center(
                        child: StoredImage(
                          source: logoPath,
                          fallback: Icon(
                            Icons.broken_image_outlined,
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),

        context: context,
      ),
    );
  }
}
