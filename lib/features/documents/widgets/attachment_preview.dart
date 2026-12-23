import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/core/design_system/spacing/app_spacing.dart';
import 'package:passfin/core/models/document_model.dart';
import 'package:passfin/features/documents/viewmodel/document_viewmodel.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

class AttachmentPreview extends ConsumerStatefulWidget {
  final Attachment attachment;

  const AttachmentPreview({super.key, required this.attachment});

  @override
  ConsumerState<AttachmentPreview> createState() => _AttachmentPreviewState();
}

class _AttachmentPreviewState extends ConsumerState<AttachmentPreview> {
  late Future<File?> _file;
  bool _renderFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _renderFailed = false;
    _file = ref
        .read(documentViewModelProvider)
        .getAttachmentFile(widget.attachment);
  }

  Widget _error(String message) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          TextButton(
            onPressed: () => setState(_load),
            child: const Text('Tentar novamente'),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<File?>(
      future: _file,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final file = snapshot.data;
        if (file == null || _renderFailed) {
          return _error('Não foi possível carregar o anexo.');
        }
        if (widget.attachment.type.contains('pdf')) {
          return Stack(
            children: [
              SfPdfViewer.file(
                file,
                enableDoubleTapZooming: false,
                interactionMode: PdfInteractionMode.pan,
                onDocumentLoadFailed: (_) {
                  if (mounted) setState(() => _renderFailed = true);
                },
              ),
              Container(color: Colors.transparent),
            ],
          );
        }
        return LayoutBuilder(
          builder: (context, constraints) => Image.file(
            file,
            fit: BoxFit.cover,
            width: double.infinity,
            cacheWidth:
                (constraints.maxWidth * MediaQuery.devicePixelRatioOf(context))
                    .round(),
            errorBuilder: (_, _, _) =>
                _error('Não foi possível carregar o anexo.'),
          ),
        );
      },
    );
  }
}
