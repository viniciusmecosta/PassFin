import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/app/navigation/app_destination.dart';
import 'package:passfin/app/viewmodel/navigation_viewmodel.dart';
import 'package:passfin/core/design_system/widgets/app_search_field.dart';
import 'package:passfin/core/models/document_model.dart';
import 'package:passfin/core/services/drive_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/documents/repository/document_repository.dart';
import 'package:passfin/features/documents/view/add_document_screen.dart';
import 'package:passfin/features/documents/view/document_detail_screen.dart';
import 'package:passfin/features/documents/view/documents_screen.dart';
import 'package:passfin/features/documents/viewmodel/document_viewmodel.dart';
import 'package:passfin/features/documents/widgets/document_form.dart';

import '../../helpers/visual_fakes.dart';

class _Repo extends Fake implements DocumentRepository {
  final documents = StreamController<List<Document>>.broadcast();
  Future<void> write = Future.value();

  @override
  Stream<List<Document>> getDocumentsStream(String userId) => documents.stream;

  @override
  Future<List<String>> getPendingAttachmentCleanup(String userId) async => [];

  @override
  String reserveDocumentId(String userId) => 'new';

  @override
  Future<void> addDocument(String userId, Document document) => write;

  @override
  Future<void> updateDocumentWithCleanup(
    String userId,
    Document document,
    List<String> driveIds,
  ) => write;
}

class _Drive extends DriveService {
  int downloads = 0;

  @override
  Future<bool> downloadToFileLimited(
    String fileId,
    File destination, {
    required int maxBytes,
    String? serverClientId,
    bool allowInteractive = true,
  }) async {
    downloads++;
    return false;
  }
}

class _FailingPick extends DocumentViewModel {
  _FailingPick() : super(repository: _Repo(), driveService: _Drive());

  String? _message;

  @override
  String? get errorMessage => _message;

  @override
  Future<Attachment?> pickAndUploadFile({VoidCallback? onPicked}) async {
    _message = 'O anexo deve ter no máximo 25 MB.';
    return null;
  }
}

Future<void> _pump(
  WidgetTester tester,
  Widget screen,
  DocumentViewModel viewModel,
) => tester.pumpWidget(
  ProviderScope(
    overrides: [
      authViewModelProvider.overrideWith(
        (ref) => AuthViewModel(
          authRepository: FakeAuthRepo(),
          listenToAuthChanges: false,
        )..currentUser = user,
      ),
      documentViewModelProvider.overrideWith((ref) => viewModel),
    ],
    child: MaterialApp(home: screen),
  ),
);

Future<void> _io(WidgetTester tester) async {
  for (var turn = 0; turn < 6; turn++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump();
  }
}

Document _document({String name = 'CNH', String type = 'jpg'}) => Document(
  id: 'd1',
  documentName: name,
  attachments: [Attachment(name: 'anexo.$type', type: type, driveId: 'drive')],
);

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('passfin-preview');
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => directory.path,
        );
  });

  tearDown(() => directory.delete(recursive: true));

  for (final type in ['exe', 'jpg']) {
    testWidgets('a failing $type preview stops and offers retry', (
      tester,
    ) async {
      final drive = _Drive();
      final viewModel = DocumentViewModel(
        repository: _Repo(),
        driveService: drive,
      )..listenToDocuments(user.id);
      await _pump(
        tester,
        DocumentDetailScreen(document: _document(type: type)),
        viewModel,
      );
      await _io(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('Não foi possível carregar o anexo.'), findsOneWidget);
      expect(drive.downloads, type == 'jpg' ? 1 : 0);

      await tester.tap(find.text('Tentar novamente'));
      await _io(tester);
      expect(drive.downloads, type == 'jpg' ? 2 : 0);
    });
  }

  testWidgets('the detail follows the saved document and flags expiry', (
    tester,
  ) async {
    final repository = _Repo();
    final viewModel = DocumentViewModel(
      repository: repository,
      driveService: _Drive(),
    )..listenToDocuments(user.id);
    await _pump(
      tester,
      DocumentDetailScreen(
        document: Document(id: 'd1', documentName: 'Antigo'),
      ),
      viewModel,
    );
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    repository.documents.add([
      Document(id: 'd1', documentName: 'Novo', expiryDate: yesterday),
    ]);
    await tester.pumpAndSettle();

    expect(find.text('Novo'), findsOneWidget);
    expect(
      find.text('${DateFormat('dd/MM/yyyy').format(yesterday)} · Vencido'),
      findsOneWidget,
    );
  });

  testWidgets('attachment errors are shown', (tester) async {
    await _pump(tester, const AddDocumentScreen(), _FailingPick());
    await tester.ensureVisible(find.text('Adicionar Anexo'));
    await tester.tap(find.text('Adicionar Anexo'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('O anexo deve ter no máximo 25 MB.'), findsOneWidget);
    expect(find.byType(DocumentForm), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('offline add and update finish as queued', (tester) async {
    final repository = _Repo()..write = Completer<void>().future;
    final viewModel = DocumentViewModel(
      repository: repository,
      driveService: _Drive(),
    );
    final document = _document();

    final added = viewModel.addDocument(user.id, document);
    await tester.pump(const Duration(seconds: 6));
    expect(await added, 'new');
    expect(viewModel.saveQueued, isTrue);

    final updated = viewModel.updateDocument(user.id, document, document);
    await tester.pump(const Duration(seconds: 6));
    expect(await updated, isTrue);
    expect(viewModel.saveQueued, isTrue);

    repository.write = Future.value();
    await viewModel.addDocument(user.id, document);
    expect(viewModel.saveQueued, isFalse);
    viewModel.dispose();
  });

  testWidgets('system back only closes the search on the visible tab', (
    tester,
  ) async {
    final navigation = NavigationViewModel();
    final viewModel = DocumentViewModel(
      repository: _Repo(),
      driveService: _Drive(),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authViewModelProvider.overrideWith(
            (ref) => AuthViewModel(
              authRepository: FakeAuthRepo(),
              listenToAuthChanges: false,
            )..currentUser = user,
          ),
          navigationViewModelProvider.overrideWith((ref) => navigation),
          documentViewModelProvider.overrideWith((ref) => viewModel),
        ],
        child: const MaterialApp(home: DocumentsScreen()),
      ),
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Buscar'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(AppSearchField), findsOneWidget);

    navigation.navigateTo(AppDestination.documents);
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(AppSearchField), findsNothing);
  });
}
