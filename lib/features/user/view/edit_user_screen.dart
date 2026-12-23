import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/design_system/widgets/app_discard_dialog.dart';
import 'package:passfin/core/design_system/widgets/app_form_page_body.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/core/utils/formatters.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';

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
  late final String _initialName;
  late final String _initialPhone;
  late final String _initialAvatar;
  final _passwordTile = ExpansibleController();

  @override
  void initState() {
    super.initState();
    final user = ref.read(authViewModelProvider).currentUser;
    _initialName = user?.name ?? '';
    _initialPhone = formatPhone(user?.phoneNumber ?? '');
    _initialAvatar = user?.avatarPath ?? '';
    _nameController = TextEditingController(text: _initialName);
    _phoneController = TextEditingController(text: _initialPhone);
    _passwordController = TextEditingController();
    _confirmPasswordController = TextEditingController();
    _avatarPath = user?.avatarPath;
  }

  bool get _isDirty =>
      _nameController.text != _initialName ||
      _phoneController.text != _initialPhone ||
      _passwordController.text.isNotEmpty ||
      _confirmPasswordController.text.isNotEmpty ||
      (_avatarPath ?? '') != _initialAvatar;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _passwordTile.dispose();
    super.dispose();
  }

  Future<void> _revealError(BuildContext field) async {
    if (_nameController.text.trim().isNotEmpty) {
      _passwordTile.expand();
      await Future<void>.delayed(kThemeAnimationDuration);
    }
    if (field.mounted) {
      await Scrollable.ensureVisible(field, alignment: 0.1);
    }
  }

  void _submit() async {
    final invalid = _formKey.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      await _revealError(invalid.first.context);
      return;
    }

    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();

    final viewModel = ref.read(authViewModelProvider);

    final result = await viewModel.updateUser(
      name: _nameController.text.trim(),
      phoneNumber: _phoneController.text.isNotEmpty
          ? _phoneController.text.replaceAll(RegExp(r'[^0-9]'), '')
          : null,
      clearPhoneNumber: _phoneController.text.isEmpty,
      avatarPath: _avatarPath,
      clearAvatarPath: _avatarPath == null || _avatarPath!.isEmpty,
      newPassword: _passwordController.text.isNotEmpty
          ? _passwordController.text
          : null,
    );

    if (mounted) {
      setState(() => _isSaving = false);

      if (result.isSuccess) {
        if (result.pendingSync) {
          SnackbarService.showInfo(
            context,
            'Salvo neste aparelho. Será sincronizado quando houver conexão.',
          );
        } else {
          SnackbarService.showSuccess(
            context,
            'Perfil atualizado com sucesso!',
          );
        }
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
    return ListenableBuilder(
      listenable: Listenable.merge([
        _nameController,
        _phoneController,
        _passwordController,
        _confirmPasswordController,
      ]),
      builder: (context, child) => PopScope(
        canPop: !_isSaving && !_isDirty,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop || _isSaving) return;
          if (await confirmDiscardChanges(context) && context.mounted) {
            Navigator.of(context).pop();
          }
        },
        child: child!,
      ),
      child: AppPageScaffold(
        maxContentWidth: 760,
        appBar: AppBar(title: const Text('Editar perfil')),
        body: AppAnimations.fadeInFromBottom(
          AppFormPageBody(
            form: UserForm(
              formKey: _formKey,
              nameController: _nameController,
              phoneController: _phoneController,
              passwordController: _passwordController,
              confirmPasswordController: _confirmPasswordController,
              passwordTileController: _passwordTile,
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
              label: 'Salvar alterações',
            ),
          ),

          context: context,
        ),
      ),
    );
  }
}
