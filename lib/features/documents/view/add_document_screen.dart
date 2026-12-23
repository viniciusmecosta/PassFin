import 'package:passfin/core/design_system/widgets/app_page_scaffold.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/app/utils/app_animations.dart';
import 'package:passfin/core/design_system/widgets/app_button.dart';
import 'package:passfin/core/design_system/widgets/app_discard_dialog.dart';
import 'package:passfin/core/design_system/widgets/app_form_page_body.dart';
import 'package:passfin/core/models/document_model.dart';
import 'package:passfin/core/services/snackbar_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/documents/viewmodel/document_viewmodel.dart';

import '../widgets/document_form.dart';

class AddDocumentScreen extends ConsumerStatefulWidget {
  final Document? originalDocument;
  final bool isNewVersion;

  const AddDocumentScreen({
    super.key,
    this.originalDocument,
    this.isNewVersion = false,
  });

  @override
  ConsumerState<AddDocumentScreen> createState() => _AddDocumentScreenState();
}

class _AddDocumentScreenState extends ConsumerState<AddDocumentScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _numberController;
  final _issueDate = ValueNotifier<DateTime?>(null);
  final _expiryDate = ValueNotifier<DateTime?>(null);
  final _additionalFields = ValueNotifier<List<Map<String, String>>>([]);
  final _attachments = ValueNotifier<List<Attachment>>([]);
  bool _hasUnsavedChanges = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.originalDocument?.documentName ?? '',
    );
    _numberController = TextEditingController(
      text: widget.originalDocument?.number ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _numberController.dispose();
    _issueDate.dispose();
    _expiryDate.dispose();
    _additionalFields.dispose();
    _attachments.dispose();
    super.dispose();
  }

  void _submit() async {
    if (_isSaving) return;
    final invalid = _formKey.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      Scrollable.ensureVisible(invalid.first.context);
      return;
    }
    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();

    final viewModel = ref.read(documentViewModelProvider);
    final userId = ref.read(authViewModelProvider).currentUser!.id;

    final newDocumentData = Document(
      documentName: _nameController.text,
      number: _numberController.text,
      issueDate: _issueDate.value,
      expiryDate: _expiryDate.value,
      additionalFields: {
        for (var field in _additionalFields.value)
          if (field['name']!.isNotEmpty) field['name']!: field['value']!,
      },
      attachments: _attachments.value,
      isPrincipal: widget.isNewVersion ? true : false,
      originalDocumentId:
          widget.originalDocument?.originalDocumentId ??
          widget.originalDocument?.id,
    );

    final newId = await viewModel.addDocument(userId, newDocumentData);
    final queued = viewModel.saveQueued;

    if (mounted) {
      if (newId != null) {
        if (widget.isNewVersion && widget.originalDocument != null) {
          final newDocumentWithId = newDocumentData.copyWith(id: newId);
          final allVersions = [
            widget.originalDocument!,
            ...widget.originalDocument!.versions,
            newDocumentWithId,
          ];
          await viewModel.setAsPrincipal(
            userId,
            newDocumentWithId,
            allVersions,
          );
        }
        if (!mounted) return;
        if (queued) {
          SnackbarService.showInfo(
            context,
            'Salvo neste aparelho. Será sincronizado quando houver conexão.',
          );
        }
        Navigator.of(context).pop();
      } else {
        setState(() => _isSaving = false);
        SnackbarService.showError(
          context,
          viewModel.errorMessage ?? 'Ocorreu um erro.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = ref.watch(documentViewModelProvider);
    return PopScope(
      canPop: !_isSaving && !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || _isSaving) return;
        if (await confirmDiscardChanges(context) && context.mounted) {
          Navigator.of(context).pop(result);
        }
      },
      child: AppPageScaffold(
        maxContentWidth: 760,
        appBar: AppBar(
          title: Text(
            widget.isNewVersion ? 'Nova Versão' : 'Adicionar Documento',
          ),
        ),
        body: AppAnimations.fadeInFromBottom(
          AppFormPageBody(
            form: DocumentForm(
              formKey: _formKey,
              nameController: _nameController,
              numberController: _numberController,
              issueDate: _issueDate,
              expiryDate: _expiryDate,
              additionalFields: _additionalFields,
              attachments: _attachments,
              onChanged: () {
                if (!_hasUnsavedChanges) {
                  setState(() => _hasUnsavedChanges = true);
                }
              },
            ),
            action: AppButton(
              onPressed: _submit,
              isLoading: _isSaving || viewModel.isLoading,
              label: 'Salvar',
            ),
          ),

          context: context,
        ),
      ),
    );
  }
}
