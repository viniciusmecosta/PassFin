import 'package:passfin/core/design_system/widgets/app_form_section_heading.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/widgets/image_picker_widget.dart';
import 'package:passfin/app/widgets/password_form_field.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/design_system/widgets/app_text_field.dart';
import 'package:passfin/core/utils/formatters.dart';

class UserForm extends ConsumerStatefulWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController nameController;
  final TextEditingController phoneController;
  final TextEditingController passwordController;
  final TextEditingController confirmPasswordController;
  final String? avatarPath;
  final Function(String?) onAvatarChanged;
  final ExpansibleController? passwordTileController;

  const UserForm({
    super.key,
    required this.formKey,
    required this.nameController,
    required this.phoneController,
    required this.passwordController,
    required this.confirmPasswordController,
    required this.avatarPath,
    required this.onAvatarChanged,
    this.passwordTileController,
  });

  @override
  ConsumerState<UserForm> createState() => _UserFormState();
}

class _UserFormState extends ConsumerState<UserForm> {
  Widget _sectionHeader(String label) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.sm),
      child: AppFormSectionHeading(title: label),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Form(
      key: widget.formKey,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: AppSpacing.md),
            Center(
              child: ImagePickerWidget(
                initialImagePath: widget.avatarPath,
                onImageSelected: (path) => widget.onAvatarChanged(path),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (widget.avatarPath?.isNotEmpty == true)
              Center(
                child: TextButton.icon(
                  onPressed: () => widget.onAvatarChanged(null),
                  icon: const Icon(Icons.no_photography_outlined, size: 18),
                  label: const Text('Remover foto'),
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                ),
              ),
            _sectionHeader('Informações pessoais'),
            AppTextField(
              controller: widget.nameController,
              label: 'Nome completo *',
              prefixIcon: Icons.badge_outlined,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? 'Insira seu nome'
                  : null,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              controller: widget.phoneController,
              label: 'Telefone',
              prefixIcon: Icons.phone_outlined,
              inputFormatters: [phoneInputFormatter],
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
            ),
            _sectionHeader('Segurança'),
            Theme(
              data: theme.copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                controller: widget.passwordTileController,
                maintainState: true,
                leading: Icon(
                  Icons.key_outlined,
                  color: theme.colorScheme.primary,
                ),
                title: Text(
                  'Alterar senha',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  'Toque para expandir',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                children: [
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Deixe em branco para manter a senha atual.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PasswordFormField(
                    controller: widget.passwordController,
                    labelText: 'Nova senha',
                    autofillHints: const [AutofillHints.newPassword],
                    validator: (value) {
                      if (value != null &&
                          value.isNotEmpty &&
                          value.length < 6) {
                        return 'A senha deve ter pelo menos 6 caracteres';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PasswordFormField(
                    controller: widget.confirmPasswordController,
                    labelText: 'Confirmar nova senha',
                    autofillHints: const [AutofillHints.newPassword],
                    validator: (value) =>
                        value != widget.passwordController.text
                        ? 'As senhas não coincidem'
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
        ),
      ),
    );
  }
}
