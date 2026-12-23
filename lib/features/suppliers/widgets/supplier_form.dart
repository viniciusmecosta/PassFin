import 'package:passfin/app/utils/navigation_utils.dart';
import 'package:passfin/core/design_system/widgets/app_form_section_heading.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/widgets/image_picker_widget.dart';
import 'package:passfin/app/widgets/stored_image.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_text_field.dart';
import 'package:passfin/core/utils/formatters.dart';
import 'package:passfin/features/credentials/widgets/saved_logos_screen.dart';

class SupplierForm extends ConsumerWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController nameController;
  final TextEditingController repNameController;
  final TextEditingController emailController;
  final TextEditingController phoneController;
  final TextEditingController notesController;
  final String? photoPath;
  final Function(String?) onPhotoChanged;
  final bool isEditing;

  const SupplierForm({
    super.key,
    required this.formKey,
    required this.nameController,
    required this.repNameController,
    required this.emailController,
    required this.phoneController,
    required this.notesController,
    required this.photoPath,
    required this.onPhotoChanged,
    this.isEditing = false,
  });

  Widget _sectionHeader(BuildContext context, String title, IconData icon) {
    return AppFormSectionHeading(title: title, icon: icon);
  }

  Widget _fieldPair(Widget first, Widget second) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 640) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: first),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: second),
            ],
          );
        }
        return Column(
          children: [
            first,
            const SizedBox(height: AppSpacing.md),
            second,
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    void selectSavedLogo() async {
      final selectedLogo = await NavigationUtils.push<String>(
        context,
        const SavedLogosScreen(isForSuppliers: true),
      );
      if (selectedLogo != null) {
        onPhotoChanged(selectedLogo);
      }
    }

    return Form(
      key: formKey,
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          const SizedBox(height: AppSpacing.md),
          Center(
            child: isEditing
                ? ImagePickerWidget(
                    initialImagePath: photoPath,
                    onImageSelected: (path) => onPhotoChanged(path),
                    radius: 40,
                    placeholderIcon: Icons.store_mall_directory,
                  )
                : CircleAvatar(
                    radius: 40,
                    child: ClipOval(
                      child: StoredImage(
                        source: photoPath,
                        size: 80,
                        fallback: const Icon(
                          Icons.store_mall_directory,
                          size: 40,
                        ),
                      ),
                    ),
                  ),
          ),
          if (isEditing) ...[
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: AppSpacing.sm,
              children: [
                TextButton.icon(
                  onPressed: selectSavedLogo,
                  icon: const Icon(
                    Icons.collections_bookmark_outlined,
                    size: 18,
                  ),
                  label: const Text('Escolher Logo'),
                ),
                if (photoPath != null)
                  TextButton.icon(
                    onPressed: () => onPhotoChanged(null),
                    icon: const Icon(Icons.no_photography_outlined, size: 18),
                    label: const Text('Remover'),
                    style: TextButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          _sectionHeader(context, 'IDENTIFICAÇÃO', Icons.store_outlined),
          const SizedBox(height: AppSpacing.sm),
          _fieldPair(
            AppTextField(
              controller: nameController,
              label: 'Nome do Fornecedor / Loja *',
              prefixIcon: Icons.storefront_outlined,
              textCapitalization: TextCapitalization.words,
              readOnly: !isEditing,
              textInputAction: TextInputAction.next,
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Informe o nome do fornecedor'
                  : null,
            ),
            AppTextField(
              controller: repNameController,
              label: 'Nome do Representante',
              prefixIcon: Icons.person_outline,
              textCapitalization: TextCapitalization.words,
              readOnly: !isEditing,
              textInputAction: TextInputAction.next,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _sectionHeader(context, 'CONTATO', Icons.contacts_outlined),
          const SizedBox(height: AppSpacing.sm),
          _fieldPair(
            AppTextField(
              controller: emailController,
              label: 'Email',
              prefixIcon: Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
              readOnly: !isEditing,
              textInputAction: TextInputAction.next,
              validator: (value) {
                if (value == null || value.isEmpty) return null;
                final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');
                if (!emailRegex.hasMatch(value)) {
                  return 'Insira um email válido';
                }
                return null;
              },
            ),
            AppTextField(
              controller: phoneController,
              label: 'Telefone / WhatsApp',
              prefixIcon: Icons.phone_outlined,
              inputFormatters: [
                PasteSanitizerInputFormatter(),
                phoneInputFormatter,
              ],
              keyboardType: TextInputType.phone,
              readOnly: !isEditing,
              textInputAction: TextInputAction.next,
              validator: (value) {
                if (value == null || value.isEmpty) return null;
                final unmasked = value.replaceAll(RegExp(r'[^0-9]'), '');
                if (unmasked.isNotEmpty && unmasked.length < 10) {
                  return 'O telefone deve ter no mínimo 10 dígitos';
                }
                return null;
              },
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _sectionHeader(context, 'EXTRAS', Icons.notes_outlined),
          const SizedBox(height: AppSpacing.sm),
          AppTextField(
            controller: notesController,
            label: 'Observações',
            prefixIcon: Icons.edit_note_outlined,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            readOnly: !isEditing,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ),
    );
  }
}
