import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/models/user_model.dart';
import 'package:passfin/features/auth/repository/auth_repository.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/user/view/edit_user_screen.dart';

class _Repository extends Fake implements AuthRepository {
  User? saved;
  Future<void>? write;

  @override
  Future<void> updateUserProfile(User user) {
    saved = user;
    return write ?? Future.value();
  }
}

const _avatar =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

Future<void> _open(WidgetTester tester, _Repository repository) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('app_security'),
    (_) async => null,
  );
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('home_widget'),
    (_) async => true,
  );
  final auth =
      AuthViewModel(authRepository: repository, listenToAuthChanges: false)
        ..currentUser = User(
          id: 'u1',
          name: 'Ana',
          email: 'ana@test.com',
          phoneNumber: '11987654321',
          avatarPath: _avatar,
        );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [authViewModelProvider.overrideWith((ref) => auth)],
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const EditUserScreen()),
              ),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('removing photo and phone clears them in the saved profile', (
    tester,
  ) async {
    final repository = _Repository();
    await _open(tester, repository);
    expect(find.text('(11) 98765-4321'), findsOneWidget);

    await tester.tap(find.text('Remover foto'));
    await tester.enterText(find.widgetWithText(TextField, 'Telefone'), '');
    await tester.tap(find.text('Salvar Alterações'));
    await tester.pumpAndSettle();

    expect(repository.saved!.avatarPath, isNull);
    expect(repository.saved!.phoneNumber, isNull);
    expect(find.byType(EditUserScreen), findsNothing);
  });

  testWidgets('a queued profile write never restores a signed out session', (
    tester,
  ) async {
    final repository = _Repository()..write = Completer<void>().future;
    await _open(tester, repository);
    final auth = ProviderScope.containerOf(
      tester.element(find.byType(EditUserScreen)),
    ).read(authViewModelProvider);

    final update = auth.updateUser(name: 'Outra');
    await tester.pump(const Duration(seconds: 1));
    auth.currentUser = null;
    await tester.pump(const Duration(seconds: 5));

    expect((await update).pendingSync, isTrue);
    expect(auth.currentUser, isNull);
  });

  testWidgets('a queued offline write closes with the sync notice', (
    tester,
  ) async {
    final repository = _Repository()..write = Completer<void>().future;
    await _open(tester, repository);

    await tester.tap(find.text('Salvar Alterações'));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(find.byType(EditUserScreen), findsNothing);
    expect(
      find.text(
        'Salvo neste aparelho. Será sincronizado quando houver conexão.',
      ),
      findsOneWidget,
    );
    expect(repository.saved!.phoneNumber, '11987654321');
  });

  testWidgets('leaving with changes asks before discarding', (tester) async {
    await _open(tester, _Repository());
    await tester.enterText(
      find.widgetWithText(TextField, 'Nome completo *'),
      'Ana Maria',
    );
    await tester.pump();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Descartar alterações?'), findsOneWidget);

    await tester.tap(find.text('Continuar editando'));
    await tester.pumpAndSettle();
    expect(find.byType(EditUserScreen), findsOneWidget);
  });

  testWidgets('a mismatched password in the collapsed tile blocks the save', (
    tester,
  ) async {
    final repository = _Repository();
    await _open(tester, repository);
    await tester.tap(find.text('Alterar Senha'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Nova Senha'),
      'segredo1',
    );
    await tester.tap(find.text('Alterar Senha'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Salvar Alterações'));
    await tester.pumpAndSettle();

    expect(repository.saved, isNull);
    expect(find.text('As senhas não coincidem'), findsOneWidget);
  });
}
