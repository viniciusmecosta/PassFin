import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/design_system/widgets/app_form_page_body.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:mask_text_input_formatter/mask_text_input_formatter.dart';

import '../widgets/user_form.dart';

class EditUserScreen extends ConsumerStatefulWidget {
  const EditUserScreen({super.key});

  @override
  ConsumerState<EditUserScreen> createState() => _EditUserScreenState();
}

class _EditUserScreenState extends ConsumerState<EditUserScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _passwordController;
  late TextEditingController _confirmPasswordController;
  String? _avatarPath;
  bool _isSaving = false;

  final _phoneMaskFormatter = MaskTextInputFormatter(
    mask: '(##) #.####.####',
    filter: {"#": RegExp(r'[0-9]')},
  );

  @override
  void initState() {
    super.initState();
    final user = ref.read(authViewModelProvider).currentUser;
    _nameController = TextEditingController(text: user?.name);
    _phoneController = TextEditingController(
      text: _phoneMaskFormatter.maskText(user?.phoneNumber ?? ''),
    );
    _passwordController = TextEditingController();
    _confirmPasswordController = TextEditingController();
    _avatarPath = user?.avatarPath;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();

    final viewModel = ref.read(authViewModelProvider);

    final result = await viewModel.updateUser(
      name: _nameController.text,
      phoneNumber: _phoneController.text.isNotEmpty
          ? _phoneMaskFormatter.unmaskText(_phoneController.text)
          : null,
      avatarPath: _avatarPath,
      newPassword: _passwordController.text.isNotEmpty
          ? _passwordController.text
          : null,
    );

    if (mounted) {
      setState(() => _isSaving = false);

      if (result.isSuccess) {
        SnackbarService.showSuccess(context, 'Perfil atualizado com sucesso!');
        Navigator.of(context).pop();
      } else if (result.profileUpdated && result.passwordUpdated == false) {
        if (result.requiresRecentLogin) {
          SnackbarService.showError(
            context,
            'Perfil atualizado. Para alterar a senha, faça login novamente por motivos de segurança.',
          );
        } else {
          SnackbarService.showError(
            context,
            'Perfil atualizado, mas ocorreu um erro na senha: ${result.errorMessage ?? "erro desconhecido"}',
          );
        }
      } else {
        SnackbarService.showError(
          context,
          result.errorMessage ?? 'Erro ao atualizar perfil.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppPageScaffold(
      maxContentWidth: 760,
      appBar: AppBar(title: const Text('Editar Perfil')),
      body: AppAnimations.fadeInFromBottom(
        AppFormPageBody(
          form: UserForm(
            formKey: _formKey,
            nameController: _nameController,
            phoneController: _phoneController,
            passwordController: _passwordController,
            confirmPasswordController: _confirmPasswordController,
            avatarPath: _avatarPath,
            onAvatarChanged: (path) {
              setState(() {
                _avatarPath = path;
              });
            },
          ),
          action: AppButton(
            onPressed: _submit,
            isLoading: _isSaving,
            label: 'Salvar Alterações',
          ),
        ),

        context: context,
      ),
    );
  }
}
