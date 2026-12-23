import 'package:firebase_auth/firebase_auth.dart' as firebase;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/features/auth/repository/auth_repository.dart';
import 'package:passfin/features/auth/view/login_screen.dart';
import 'package:passfin/features/auth/view/register_screen.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';

class _Repository extends Fake implements AuthRepository {
  final passwords = <String>[];

  @override
  Future<firebase.UserCredential> signInWithEmail(
    String email,
    String password,
  ) async {
    passwords.add(password);
    throw firebase.FirebaseAuthException(code: 'network-request-failed');
  }
}

Widget _app(_Repository repository, Widget home) => ProviderScope(
  overrides: [
    authViewModelProvider.overrideWith(
      (ref) =>
          AuthViewModel(authRepository: repository, listenToAuthChanges: false),
    ),
  ],
  child: MaterialApp(home: home),
);

void main() {
  testWidgets('"Tentar sem espaços" retries with the trimmed password', (
    tester,
  ) async {
    final repository = _Repository();
    await tester.pumpWidget(_app(repository, const LoginScreen()));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'E-mail'),
      'ana@test.com',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Senha'),
      ' segredo1 ',
    );
    await tester.ensureVisible(find.text('Entrar'));
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tentar sem espaços'));
    await tester.pumpAndSettle();

    expect(repository.passwords, [' segredo1 ', 'segredo1']);
    expect(
      find.text(
        'Sem conexão com a internet. Verifique sua rede e tente novamente.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('typing only the name asks before discarding the register form', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _Repository(),
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const RegisterScreen()),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Nome completo'),
      'Ana',
    );
    await tester.pump();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Descartar alterações?'), findsOneWidget);

    await tester.tap(find.text('Descartar'));
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScreen), findsNothing);
  });
}
