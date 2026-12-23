@Timeout(Duration(seconds: 15))
library;

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passfin/core/models/credential_model.dart';
import 'package:passfin/core/models/expense_model.dart';
import 'package:passfin/core/money/money.dart';
import 'package:passfin/core/services/pending_write.dart';
import 'package:passfin/features/category/repository/category_budget_repository.dart';
import 'package:passfin/features/credentials/repository/credential_repository.dart';
import 'package:passfin/features/expenses/repository/expense_repository.dart';
import 'package:passfin/features/goals/repository/savings_goal_repository.dart';
import 'package:passfin/features/trash/repository/trash_repository.dart';

import '../../helpers/firebase_emulator_plugins_stub.dart'
    if (dart.library.js_interop) '../../helpers/firebase_emulator_plugins_web.dart';

const _enabled = bool.fromEnvironment('VAULT_EMULATOR_TESTS');
const _server = GetOptions(source: Source.server);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (_enabled) registerFirebaseEmulatorPlugins();

  group('escritas sem conexão', () {
    late FirebaseApp app;
    late FirebaseFirestore firestore;
    late String uid;
    late DocumentReference<Map<String, dynamic>> user;
    final listeners = <StreamSubscription<Object?>>[];

    setUp(() async {
      app = await Firebase.initializeApp(
        name: 'offline-${DateTime.now().microsecondsSinceEpoch}',
        options: const FirebaseOptions(
          apiKey: 'demo-api-key',
          appId: '1:123456789:web:abcdef',
          messagingSenderId: '123456789',
          projectId: 'demo-keybudget',
        ),
      );
      final auth = FirebaseAuth.instanceFor(app: app);
      await auth.useAuthEmulator('127.0.0.1', 9099);
      firestore = FirebaseFirestore.instanceFor(app: app);
      firestore.settings = const Settings(persistenceEnabled: false);
      firestore.useFirestoreEmulator('127.0.0.1', 8080);
      final credential = await auth.createUserWithEmailAndPassword(
        email: 'offline-${DateTime.now().microsecondsSinceEpoch}@example.test',
        password: 'synthetic-test-password',
      );
      uid = credential.user!.uid;
      user = firestore.collection('users').doc(uid);
      await user.set({'name': 'Teste'});
    });

    tearDown(() async {
      for (final listener in listeners) {
        await listener.cancel();
      }
      listeners.clear();
      onQueuedWriteRejected = null;
      await app.delete();
    });

    Future<void> cache(String collection) async {
      final loaded = Completer<void>();
      listeners.add(
        user
            .collection(collection)
            .snapshots(includeMetadataChanges: true)
            .listen((snapshot) {
              if (!snapshot.metadata.isFromCache && !loaded.isCompleted) {
                loaded.complete();
              }
            }),
      );
      await loaded.future;
    }

    Future<void> reconnect() async {
      await firestore.enableNetwork();
      await firestore.waitForPendingWrites();
    }

    Expense expense(String id, {String? rule}) => Expense.withMoney(
      money: Money.fromCents(1990),
      date: DateTime(2026, 12, 10),
      categoryId: 'food',
    ).copyWith(id: id, recurringExpenseId: rule);

    test('exclui, desfaz e sincroniza um lançamento', () async {
      final expenses = ExpenseRepository(firestore: firestore);
      final trash = TrashRepository(firestore: firestore);
      await expenses.addExpense(uid, expense('e1'));
      await expenses.addExpense(uid, expense('e2'));
      await cache('expenses');
      await cache('trash');
      await firestore.disableNetwork();

      await trash.move(uid, collection: 'expenses', ids: ['e1'], title: 'Um');
      await trash.move(uid, collection: 'expenses', ids: ['e2'], title: 'Dois');
      final entries = await trash.watch(uid).first;
      expect(entries.map((entry) => entry.title), ['Dois', 'Um']);
      await trash.restore(uid, entries.first.id);

      await reconnect();
      final saved = await user.collection('expenses').get(_server);
      expect(saved.docs.map((doc) => doc.id), ['e2']);
      final left = await user.collection('trash').get(_server);
      expect(left.docs.single['title'], 'Um');
      await trash.deleteForever(uid, left.docs.single.id);
      expect((await user.collection('trash').get(_server)).docs, isEmpty);
    });

    test('suprime recorrência sem apagar vínculos do servidor', () async {
      final expenses = ExpenseRepository(firestore: firestore);
      final trash = TrashRepository(firestore: firestore);
      await expenses.addExpense(uid, expense('r1', rule: 'rule'));
      await cache('expenses');
      await firestore.disableNetwork();
      await trash.moveRecurringExpense(uid, 'r1');
      final entry = (await trash.watch(uid).first).single;
      await reconnect();

      final occurrences = user.collection('recurrence_occurrences');
      final saved = (await occurrences.get(_server)).docs.single;
      expect(saved['state'], 'suppressed');
      expect(saved['expenseIds'], ['r1']);
      expect(saved['recurringExpenseId'], 'rule');

      await trash.restore(uid, entry.id);
      expect(
        (await occurrences.get(_server)).docs.single['state'],
        'materialized',
      );
    });

    test('movimenta metas uma única vez e respeita o saldo', () async {
      final goals = SavingsGoalRepository(firestore: firestore);
      await goals.createGoal(uid, name: 'Reserva', targetMinor: 10000);
      await cache('goals');
      final id = (await goals.watchGoals(uid).first).single.id;
      final movement = goals.reserveMovementId(uid);
      await goals.moveAmount(uid, id, 3000, movementId: movement);
      await goals.moveAmount(uid, id, 3000, movementId: movement);
      await expectLater(
        goals.moveAmount(uid, id, 500, movementId: movement),
        throwsA(anything),
      );

      await firestore.disableNetwork();
      await goals.moveAmount(uid, id, 2000);
      await expectLater(
        goals.moveAmount(
          uid,
          id,
          2000,
          movementId: goals.reserveMovementId(uid),
          isRetry: true,
        ),
        throwsStateError,
      );
      await expectLater(goals.moveAmount(uid, id, -5001), throwsStateError);
      expect((await goals.watchGoals(uid).first).single.savedMinor, 5000);
      await reconnect();
      final saved = await user.collection('goals').doc(id).get(_server);
      expect(saved['savedMinor'], 5000);

      await firestore.disableNetwork();
      expect(await goals.deleteGoal(uid, id), isFalse);
      expect((await goals.watchGoals(uid).first).single.isDeleting, isTrue);
      await reconnect();
      await goals.resumePendingDeletions(uid);
      expect((await user.collection('goals').get(_server)).docs, isEmpty);
      expect(
        (await user.collection('goal_movements').get(_server)).docs,
        isEmpty,
      );
    });

    test('exclui pasta e solta as credenciais de uma vez', () async {
      final repository = CredentialRepository(firestore: firestore);
      final folders = user.collection('folders');
      final credentials = user.collection('credentials');
      await folders.doc('f1').set({
        'name': 'Pasta',
        'created_at': '2026-12-01T00:00:00.000',
      });
      for (var index = 0; index < 10; index++) {
        await credentials
            .doc('c$index')
            .set(
              Credential(
                id: 'c$index',
                location: 'Banco $index',
                login: 'owner',
                encryptedPassword: 'x',
                folderId: 'f1',
              ).toMap(),
            );
      }
      await cache('folders');
      await cache('credentials');
      await firestore.disableNetwork();
      final deletion = repository.deleteFolder(uid, 'f1');
      await Future<void>.delayed(const Duration(milliseconds: 500));
      await reconnect();
      await deletion;
      expect((await folders.get(_server)).docs, isEmpty);
      final saved = (await credentials.get(_server)).docs;
      expect(saved, hasLength(10));
      expect(saved.every((doc) => doc['folder_id'] == null), isTrue);
    });

    test('orçamento altera só a categoria escolhida', () async {
      final budgets = CategoryBudgetRepository(firestore: firestore);
      final month = DateTime(2026, 12);
      await budgets.setMonthlyBudget(uid, month, 'food', 10000);
      await budgets.setMonthlyBudget(uid, month, 'home', 20000);
      await budgets.setMonthlyBudget(uid, month, 'food', null);
      final saved = await user
          .collection('category_budget_months')
          .doc('2026-12')
          .get(_server);
      expect(saved['limits'], {'food': 0, 'home': 20000});
    });

    test('avisa quando o servidor recusa o que ficou na fila', () async {
      final goals = SavingsGoalRepository(firestore: firestore);
      await goals.createGoal(uid, name: 'Viagem', targetMinor: 10000);
      final id = (await user.collection('goals').get(_server)).docs.single.id;
      await firestore.disableNetwork();
      final rejected = Completer<void>();
      onQueuedWriteRejected = rejected.complete;
      final pending = user.collection('goals').doc(id).delete();
      final late = firestore.batch()
        ..update(user.collection('goals').doc(id), {'name': 'X'});
      queueWrite(late.commit());
      await firestore.enableNetwork();
      await pending;
      await rejected.future;
    });
  }, skip: !_enabled);
}
