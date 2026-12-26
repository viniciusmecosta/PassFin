import 'package:passfin/app/utils/keep_alive.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/core/services/atomic_write.dart';
import 'package:passfin/features/goals/model/savings_goal.dart';

class GoalMovement {
  final String id;
  final int amountMinor;
  final DateTime createdAt;

  const GoalMovement({
    required this.id,
    required this.amountMinor,
    required this.createdAt,
  });

  factory GoalMovement.fromMap(String id, Map<String, dynamic> data) =>
      GoalMovement(
        id: id,
        amountMinor: data['amountMinor'] as int,
        createdAt: (data['createdAt'] as Timestamp).toDate(),
      );
}

class SavingsGoalRepository {
  final FirebaseFirestore? _customFirestore;

  SavingsGoalRepository({FirebaseFirestore? firestore})
    : _customFirestore = firestore;

  FirebaseFirestore get _firestore =>
      _customFirestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _collection(String userId) =>
      _firestore.collection('users').doc(userId).collection('goals');

  CollectionReference<Map<String, dynamic>> _movements(String userId) =>
      _firestore.collection('users').doc(userId).collection('goal_movements');

  CollectionReference<Map<String, dynamic>> _deletions(String userId) =>
      _firestore.collection('users').doc(userId).collection('goal_deletions');

  Stream<List<SavingsGoal>> watchGoals(String userId) => _collection(userId)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map(
              (document) => SavingsGoal.fromMap(document.id, document.data()),
            )
            .toList(),
      );

  Stream<List<GoalMovement>> watchMovements(String userId, String goalId) =>
      _movements(userId)
          .where('goalId', isEqualTo: goalId)
          .snapshots()
          .map((snapshot) {
            final movements = snapshot.docs
                .map(
                  (document) =>
                      GoalMovement.fromMap(document.id, document.data()),
                )
                .toList();
            movements.sort((a, b) => b.createdAt.compareTo(a.createdAt));
            return movements;
          });

  Future<void> createGoal(
    String userId, {
    required String name,
    required int targetMinor,
    DateTime? deadline,
  }) async {
    if (name.trim().isEmpty || targetMinor <= 0) {
      throw ArgumentError('Informe nome e valor válidos para a meta.');
    }
    final document = _collection(userId).doc();
    await document.set(
      SavingsGoal(
        id: document.id,
        name: name.trim(),
        targetMinor: targetMinor,
        savedMinor: 0,
        createdAt: DateTime.now(),
        deadline: deadline,
      ).toMap(),
    );
  }

  Future<void> updateGoal(
    String userId,
    String goalId, {
    required String name,
    required int targetMinor,
    DateTime? deadline,
  }) async {
    if (name.trim().isEmpty || targetMinor <= 0) {
      throw ArgumentError('Informe nome e valor válidos para a meta.');
    }
    await _collection(userId).doc(goalId).update({
      'name': name.trim(),
      'targetMinor': targetMinor,
      'deadline': deadline == null ? null : Timestamp.fromDate(deadline),
    });
  }

  String reserveMovementId(String userId) => _movements(userId).doc().id;

  Future<void> moveAmount(
    String userId,
    String goalId,
    int amountMinor, {
    String? movementId,
    bool isRetry = false,
  }) async {
    if (amountMinor == 0) {
      throw ArgumentError('Informe um valor diferente de zero.');
    }
    final goalDocument = _collection(userId).doc(goalId);
    final movementDocument = _movements(userId).doc(movementId);
    await runAtomic(
      _firestore,
      probe: goalDocument,
      body: (transaction) async {
        final previous = await transaction.tryGet(movementDocument);
        if (previous == null && isRetry) {
          throw StateError('Conecte-se à internet para confirmar este valor.');
        }
        if (previous?.exists == true) {
          if (previous!.data()?['amountMinor'] == amountMinor) return;
          throw StateError(
            'O valor anterior já foi registrado. Feche e confira o saldo da meta.',
          );
        }
        final snapshot = await transaction.get(goalDocument);
        if (!snapshot.exists) {
          throw StateError('Meta não encontrada.');
        }
        final goal = SavingsGoal.fromMap(goalId, snapshot.data()!);
        if (goal.isArchived || goal.isDeleting) {
          throw StateError('A meta não está disponível para movimentações.');
        }
        if (goal.savedMinor + amountMinor < 0) {
          throw StateError('O saldo da meta não pode ficar negativo.');
        }
        transaction.update(goalDocument, {
          'savedMinor': FieldValue.increment(amountMinor),
        });
        transaction.set(movementDocument, {
          'goalId': goalId,
          'amountMinor': amountMinor,
          'createdAt': Timestamp.fromDate(DateTime.now()),
        });
      },
    );
  }

  Future<void> setArchived(String userId, String goalId, bool archived) =>
      _collection(userId).doc(goalId).update({'archived': archived});

  Future<bool> deleteGoal(String userId, String goalId) async {
    final goalDocument = _collection(userId).doc(goalId);
    final deletionDocument = _deletions(userId).doc(goalId);
    final confirmed = await runAtomic(
      _firestore,
      probe: goalDocument,
      body: (transaction) async {
        final goal = await transaction.get(goalDocument);
        final deletion = await transaction.tryGet(deletionDocument);
        if (goal.exists) {
          transaction.update(goalDocument, {'deleting': true});
        }
        transaction.set(deletionDocument, {
          'startedAt':
              deletion?.data()?['startedAt'] ?? FieldValue.serverTimestamp(),
        });
      },
    );
    if (confirmed) {
      await _completeDeletion(
        userId,
        goalId,
      ).timeout(const Duration(seconds: 30));
    }
    return confirmed;
  }

  Future<void> _deleteMovements(String userId, String goalId) async {
    while (true) {
      final page = await _movements(userId)
          .where('goalId', isEqualTo: goalId)
          .limit(400)
          .get(const GetOptions(source: Source.server));
      if (page.docs.isEmpty) return;
      final batch = _firestore.batch();
      for (final document in page.docs) {
        batch.delete(document.reference);
      }
      await batch.commit();
    }
  }

  Future<void> _completeDeletion(String userId, String goalId) async {
    await _deleteMovements(userId, goalId);
    await _collection(userId).doc(goalId).delete();
    await _deleteMovements(userId, goalId);
    await _deletions(userId).doc(goalId).delete();
  }

  Future<void> resumePendingDeletions(String userId) async {
    final jobs = await _deletions(userId)
        .get(const GetOptions(source: Source.server));
    var failed = false;
    for (final job in jobs.docs) {
      try {
        await _completeDeletion(
          userId,
          job.id,
        ).timeout(const Duration(seconds: 30));
      } catch (_) {
        failed = true;
      }
    }
    if (failed) {
      throw StateError('Algumas exclusões ainda não foram concluídas.');
    }
  }
}

final savingsGoalRepositoryProvider = Provider<SavingsGoalRepository>(
  (ref) => SavingsGoalRepository(),
);

final savingsGoalsProvider = StreamProvider.autoDispose
    .family<List<SavingsGoal>, String>((ref, userId) {
      ref.keepAliveFor();
      return ref.read(savingsGoalRepositoryProvider).watchGoals(userId);
    });

final goalMovementsProvider = StreamProvider.autoDispose
    .family<List<GoalMovement>, ({String userId, String goalId})>(
      (ref, scope) => ref
          .read(savingsGoalRepositoryProvider)
          .watchMovements(scope.userId, scope.goalId),
    );
