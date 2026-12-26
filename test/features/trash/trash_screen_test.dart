import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:passfin/core/models/user_model.dart';
import 'package:passfin/features/auth/repository/auth_repository.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/trash/repository/trash_repository.dart';
import 'package:passfin/features/trash/view/trash_screen.dart';

class _Auth extends Fake implements AuthRepository {}

class _Trash extends Fake implements TrashRepository {
  final restoring = Completer<void>();

  @override
  Stream<List<TrashEntry>> watch(String userId) => Stream.value([
    TrashEntry(
      id: 't1',
      collection: 'credentials',
      title: 'Portal',
      deletedAt: DateTime(2026, 12, 1),
      records: const [],
    ),
  ]);

  @override
  Future<void> restore(String userId, String trashId) => restoring.future;
}

void main() {
  testWidgets('disables the busy row and shows the repository message', (
    tester,
  ) async {
    final trash = _Trash();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authViewModelProvider.overrideWith(
            (ref) => AuthViewModel(
              authRepository: _Auth(),
              listenToAuthChanges: false,
            )..currentUser = User(id: 'u1', name: 'A', email: 'a@test.com'),
          ),
          trashRepositoryProvider.overrideWithValue(trash),
        ],
        child: const MaterialApp(home: TrashScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ações de Portal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restaurar'));
    await tester.pumpAndSettle();

    final menu = find.byWidgetPredicate(
      (widget) => widget is PopupMenuButton<String>,
    );
    expect(tester.widget<PopupMenuButton<String>>(menu).enabled, isFalse);

    trash.restoring.completeError(
      StateError('O prazo para restaurar este item terminou.'),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('O prazo para restaurar este item terminou.'),
      findsOneWidget,
    );
    expect(tester.widget<PopupMenuButton<String>>(menu).enabled, isTrue);
  });
}
