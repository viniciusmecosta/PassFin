import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/app/config/app_theme.dart';
import 'package:passfin/app/navigation/app_destination.dart';
import 'package:passfin/app/viewmodel/navigation_viewmodel.dart';
import 'package:passfin/core/models/credential_model.dart';
import 'package:passfin/core/models/folder_model.dart';
import 'package:passfin/core/security/vault_crypto.dart';
import 'package:passfin/core/security/vault_session.dart';
import 'package:passfin/core/services/encryption_service.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/credentials/repository/credential_repository.dart';
import 'package:passfin/features/credentials/view/add_credential_screen.dart';
import 'package:passfin/features/credentials/view/credential_detail_screen.dart';
import 'package:passfin/features/credentials/view/credentials_screen.dart';
import 'package:passfin/features/credentials/viewmodel/credential_viewmodel.dart';
import 'package:passfin/features/credentials/widgets/create_folder_dialog.dart';
import 'package:passfin/features/credentials/widgets/credential_form.dart';
import 'package:passfin/features/credentials/widgets/credential_list_tile.dart';
import 'package:passfin/features/credentials/widgets/credential_ticket.dart';

import '../../core/security/memory_vault_store.dart';
import '../../helpers/visual_fakes.dart';

const _longFolder = 'Pasta com um nome extremamente comprido para estourar';
const _logo =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

class _Repo extends Fake implements CredentialRepository {
  _Repo([this.credentials = const []]);

  final List<Credential> credentials;
  final updates = <Credential>[];
  final adds = <Credential>[];
  Future<void> write = Future.value();
  int folderWrites = 0;
  Completer<void> folder = Completer<void>();

  @override
  Future<void> addFolder(String userId, Folder value) {
    folderWrites++;
    return folder.future;
  }

  @override
  Stream<List<Credential>> getCredentialsStreamForUser(String userId) =>
      Stream.value(credentials);

  @override
  Stream<List<Folder>> getFoldersStreamForUser(String userId) => Stream.value([
    Folder(id: 'f1', name: _longFolder, createdAt: DateTime(2026)),
  ]);

  @override
  String reserveCredentialId(String userId) => 'new';

  @override
  Future<void> addCredential(String userId, Credential credential) {
    adds.add(credential);
    return write;
  }

  @override
  Future<void> updateCredential(String userId, Credential credential) {
    updates.add(credential);
    return write;
  }
}

EncryptionService _encryption() => EncryptionService(
  userId: userId,
  cipher: VaultCipher(keyId: 'key', key: List.filled(32, 3)),
);

Credential _credential(
  EncryptionService encryption, {
  String id = 'c1',
  String location = 'Portal',
  String? folderId,
  String? logoPath,
  String? phone,
}) => Credential(
  id: id,
  location: location,
  login: 'owner',
  encryptedPassword: encryption.encryptData('segredo', recordId: id),
  folderId: folderId,
  logoPath: logoPath,
  phoneNumber: phone,
);

AuthViewModel _auth() =>
    AuthViewModel(authRepository: FakeAuthRepo(), listenToAuthChanges: false)
      ..currentUser = user;

Future<void> _pumpPushed(
  WidgetTester tester,
  Widget screen,
  CredentialViewModel viewModel, {
  VaultSession? vault,
}) async {
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authViewModelProvider.overrideWith((ref) => _auth()),
        credentialViewModelProvider.overrideWith((ref) => viewModel),
        vaultSessionProvider.overrideWith(
          (ref) => vault ?? VaultSession(store: MemoryVaultStore()),
        ),
      ],
      child: MaterialApp(
        navigatorKey: navigator,
        theme: AppTheme.getTheme(isDark: true),
        home: const Scaffold(),
      ),
    ),
  );
  navigator.currentState!.push(MaterialPageRoute<void>(builder: (_) => screen));
  await tester.pumpAndSettle();
}

void main() {
  test('root search finds credentials inside folders', () async {
    final encryption = _encryption();
    final viewModel = CredentialViewModel(
      repository: _Repo([
        _credential(encryption, location: 'Banco', folderId: 'f1'),
      ]),
      encryptionService: encryption,
    )..listenToCredentials(userId);
    await Future<void>.delayed(Duration.zero);
    expect(viewModel.currentDisplayItems.whereType<Credential>(), isEmpty);
    viewModel.setSearchQuery('banco');
    expect(viewModel.currentDisplayItems.whereType<Credential>(), hasLength(1));
    viewModel.dispose();
  });

  test('credentials of a missing folder stay reachable at the root', () async {
    final encryption = _encryption();
    final viewModel = CredentialViewModel(
      repository: _Repo([
        _credential(encryption, location: 'Banco', folderId: 'apagada'),
      ]),
      encryptionService: encryption,
    )..listenToCredentials(userId);
    await Future<void>.delayed(Duration.zero);
    expect(viewModel.currentDisplayItems.whereType<Credential>(), hasLength(1));
    viewModel.dispose();
  });

  test('a typed password replaces an undecryptable one', () async {
    final encryption = _encryption();
    final repository = _Repo();
    final viewModel = CredentialViewModel(
      repository: repository,
      encryptionService: encryption,
    );
    final broken = _credential(encryption)
        .copyWith(encryptedPassword: 'iv:legacy');

    expect(
      await viewModel.updateCredential(
        userId: userId,
        originalCredential: broken,
        location: 'Portal',
        login: 'owner',
        newPlainPassword: 'nova',
      ),
      isTrue,
    );
    expect(
      encryption.decryptData(
        repository.updates.single.encryptedPassword,
        recordId: 'c1',
      ),
      'nova',
    );
    viewModel.dispose();
  });

  test('an unavailable vault blocks updates with a typed password', () async {
    final repository = _Repo();
    final cipher = VaultCipher(keyId: 'key', key: List.filled(32, 3));
    final encryption = EncryptionService(userId: userId, cipher: cipher);
    final credential = _credential(encryption);
    cipher.dispose();
    for (final viewModel in [
      CredentialViewModel(
        repository: repository,
        encryptionService: encryption,
      ),
      CredentialViewModel(
        repository: repository,
        encryptionResolver: () =>
            VaultSession(store: MemoryVaultStore()).encryption,
      ),
    ]) {
      await expectLater(
        viewModel.updateCredential(
          userId: userId,
          originalCredential: credential,
          location: 'Portal',
          login: 'owner',
          newPlainPassword: 'nova',
        ),
        throwsA(isA<VaultException>()),
      );
      viewModel.dispose();
    }
    expect(repository.updates, isEmpty);
  });

  testWidgets('an offline save closes with a queued notice', (tester) async {
    final repository = _Repo()..write = Completer<void>().future;
    final viewModel = CredentialViewModel(
      repository: repository,
      encryptionService: _encryption(),
    );
    await _pumpPushed(tester, const AddCredentialScreen(), viewModel);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Portal');
    await tester.enterText(fields.at(1), 'owner');
    await tester.enterText(fields.at(2), 'senha');
    await tester.tap(find.text('Salvar credencial'));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    expect(find.byType(AddCredentialScreen), findsNothing);
    expect(find.textContaining('Salvo neste aparelho'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('saving validates fields scrolled out of view', (tester) async {
    tester.view.physicalSize = const Size(320, 420);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _Repo();
    final viewModel = CredentialViewModel(
      repository: repository,
      encryptionService: _encryption(),
    );
    await _pumpPushed(tester, const AddCredentialScreen(), viewModel);
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar credencial'));
    await tester.pumpAndSettle();

    expect(repository.adds, isEmpty);
    expect(
      find.text('Informe o local ou serviço').hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('editing keeps the phone and warns before discarding', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final encryption = _encryption();
    final viewModel = CredentialViewModel(
      repository: _Repo(),
      encryptionService: encryption,
    )..listenToCredentials(userId);
    await _pumpPushed(
      tester,
      CredentialDetailScreen(
        credential: _credential(
          encryption,
          phone: '11987654321',
          logoPath: _logo,
          folderId: 'f1',
        ),
      ),
      viewModel,
    );
    await tester.tap(find.byTooltip('Editar'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final login = tester.widget<EditableText>(
      find.descendant(
        of: find.widgetWithText(TextFormField, 'Login / Usuário *'),
        matching: find.byType(EditableText),
      ),
    );
    expect(login.autocorrect, isFalse);
    expect(login.enableSuggestions, isFalse);

    final phone = find.widgetWithText(TextFormField, 'Telefone');
    await tester.ensureVisible(phone);
    await tester.showKeyboard(phone);
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '(11) 98765-432',
        selection: TextSelection.collapsed(offset: 14),
      ),
    );
    await tester.pump();
    expect(find.text('(11) 9876-5432'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Descartar alterações?'), findsOneWidget);
    await tester.tap(find.text('Descartar'));
    await tester.pumpAndSettle();
    expect(find.byType(CredentialDetailScreen), findsNothing);
  });

  testWidgets('a loading vault is not reported as a decryption error', (
    tester,
  ) async {
    final store = MemoryVaultStore();
    final first = VaultSession(store: store);
    await tester.runAsync(() => first.open(userId));
    final credential = _credential(first.encryption);
    final vault = VaultSession(store: store);
    final viewModel = CredentialViewModel(
      repository: _Repo(),
      encryptionResolver: () => vault.encryption,
    );
    await _pumpPushed(
      tester,
      CredentialDetailScreen(credential: credential),
      viewModel,
      vault: vault,
    );
    expect(find.text('Senha indisponível'), findsOneWidget);
    expect(find.text('Redefinir'), findsNothing);

    await tester.runAsync(() => vault.open(userId));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mostrar senha'));
    await tester.pumpAndSettle();
    expect(find.text('segredo'), findsOneWidget);
  });

  testWidgets('image export asks before including the password', (
    tester,
  ) async {
    final encryption = _encryption();
    await _pumpPushed(
      tester,
      CredentialDetailScreen(credential: _credential(encryption)),
      CredentialViewModel(repository: _Repo(), encryptionService: encryption),
    );
    await tester.tap(find.byTooltip('Exportar como imagem'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exportar com fundo claro'));
    await tester.pumpAndSettle();
    expect(find.textContaining('senha em texto legível'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('the exported ticket follows the export theme', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.getTheme(isDark: true),
        home: SingleChildScrollView(
          child: CredentialTicket(
            theme: AppTheme.lightTheme,
            logoPath: null,
            location: 'Portal',
            login: 'owner',
            password: 'segredo',
            email: '',
            phone: '',
            notes: '',
          ),
        ),
      ),
    );
    final panel = tester.widget<Container>(
      find
          .ancestor(of: find.text('Portal'), matching: find.byType(Container))
          .first,
    );
    final color = (panel.decoration! as BoxDecoration).color!;
    expect(color.computeLuminance(), greaterThan(0.7));
    expect(find.text('GERADO VIA PASSFIN'), findsOneWidget);
  });

  testWidgets('system back only closes a folder on the visible tab', (
    tester,
  ) async {
    final navigation = NavigationViewModel();
    final viewModel = CredentialViewModel(
      repository: _Repo(),
      encryptionService: _encryption(),
    )..listenToCredentials(userId);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authViewModelProvider.overrideWith((ref) => _auth()),
          navigationViewModelProvider.overrideWith((ref) => navigation),
          credentialViewModelProvider.overrideWith((ref) => viewModel),
          vaultSessionProvider.overrideWith(
            (ref) => VaultSession(store: MemoryVaultStore()),
          ),
        ],
        child: const MaterialApp(home: CredentialsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    viewModel.enterFolder('f1');
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(viewModel.currentFolderId, 'f1');
    expect(navigation.tabHandlesBack(AppDestination.credentials), isTrue);

    navigation.navigateTo(AppDestination.credentials);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(viewModel.currentFolderId, isNull);
    expect(navigation.tabHandlesBack(AppDestination.credentials), isFalse);
  });

  testWidgets('changing only the logo warns before discarding', (tester) async {
    await _pumpPushed(
      tester,
      const AddCredentialScreen(),
      CredentialViewModel(
        repository: _Repo(),
        encryptionService: _encryption(),
      ),
    );
    tester
        .widget<CredentialForm>(find.byType(CredentialForm))
        .onLogoChanged(_logo);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Descartar alterações?'), findsOneWidget);
  });

  testWidgets('a folder is created once and failures are shown', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 420);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _Repo();
    await _pumpPushed(
      tester,
      const Scaffold(body: CreateFolderDialog(userId: userId)),
      CredentialViewModel(
        repository: repository,
        encryptionService: _encryption(),
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField), 'Bancos');
    await tester.ensureVisible(find.text('Criar pasta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Criar pasta'));
    await tester.pump();
    await tester.tap(find.byType(ElevatedButton), warnIfMissed: false);
    expect(repository.folderWrites, 1);

    repository.folder.completeError(StateError('offline'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Não foi possível criar a pasta'),
      findsOneWidget,
    );
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('a malformed saved logo falls back to the icon', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: CredentialListTile(
              credential: _credential(_encryption(), logoPath: '%%%'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.vpn_key_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
