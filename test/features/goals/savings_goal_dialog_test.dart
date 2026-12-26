import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passfin/app/config/app_theme.dart';
import 'package:passfin/core/models/user_model.dart';
import 'package:passfin/features/auth/viewmodel/auth_viewmodel.dart';
import 'package:passfin/features/goals/model/savings_goal.dart';
import 'package:passfin/features/goals/repository/savings_goal_repository.dart';
import 'package:passfin/features/goals/view/savings_goals_screen.dart';
import 'package:passfin/features/goals/widgets/goal_dialogs.dart';

class _Auth extends AuthViewModel {
  _Auth() : super(listenToAuthChanges: false);

  @override
  User? get currentUser =>
      User(id: 'user', name: 'Teste', email: 'teste@example.com');
}

class _Goals extends SavingsGoalRepository {
  final moves = <int>[];
  final movementIds = <String?>[];
  final retries = <bool>[];
  Completer<void> pending = Completer<void>();

  @override
  Stream<List<SavingsGoal>> watchGoals(String userId) => Stream.value([
    SavingsGoal(
      id: 'goal',
      name: 'Reserva',
      targetMinor: 10000,
      savedMinor: 5000,
      createdAt: DateTime(2026, 10, 1),
    ),
  ]);

  @override
  Future<void> resumePendingDeletions(String userId) async {}

  @override
  String reserveMovementId(String userId) => 'movimento';

  @override
  Future<void> moveAmount(
    String userId,
    String goalId,
    int amountMinor, {
    String? movementId,
    bool isRetry = false,
  }) {
    movementIds.add(movementId);
    retries.add(isRetry);
    moves.add(amountMinor);
    return pending.future;
  }
}

void main() {
  testWidgets('movement dialog blocks double submit and survives a failure', (
    tester,
  ) async {
    final repository = _Goals();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          savingsGoalRepositoryProvider.overrideWithValue(repository),
          authViewModelProvider.overrideWith((ref) => _Auth()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const SavingsGoalsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adicionar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();
    expect(find.text('Informe um valor maior que zero'), findsOneWidget);

    await tester.enterText(find.byType(EditableText), '1500');
    await tester.tap(find.text('Confirmar'));
    await tester.pump();
    await tester.tap(find.byType(ElevatedButton), warnIfMissed: false);
    await tester.drag(find.byType(GoalMoveDialog), const Offset(0, 500));
    await tester.dragFrom(
      tester.getTopLeft(find.byType(GoalMoveDialog)) + const Offset(400, 4),
      const Offset(0, 500),
    );
    await tester.tapAt(const Offset(5, 5));
    await tester.pump(const Duration(seconds: 1));
    expect(repository.moves, [1500]);
    expect(find.byType(GoalMoveDialog), findsOneWidget);

    repository.pending.completeError(Exception('offline'));
    await tester.pumpAndSettle();
    expect(find.byType(GoalMoveDialog), findsOneWidget);
    expect(find.text('R\$ 15,00'), findsOneWidget);
    expect(
      find.text('Não foi possível atualizar a meta. Tente novamente.'),
      findsOneWidget,
    );

    repository.pending = Completer<void>()..complete();
    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();
    expect(find.byType(GoalMoveDialog), findsNothing);
    expect(repository.moves, [1500, 1500]);
    expect(repository.movementIds, ['movimento', 'movimento']);
    expect(repository.retries, [false, true]);
    await tester.pump(const Duration(seconds: 4));
  });
}
