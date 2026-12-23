import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/core/models/recurring_expense_model.dart';

class RecurringExpenseRepository {
  final FirebaseFirestore? _customFirestore;

  RecurringExpenseRepository({FirebaseFirestore? firestore})
    : _customFirestore = firestore;

  FirebaseFirestore get _firestore =>
      _customFirestore ?? FirebaseFirestore.instance;

  CollectionReference<RecurringExpense> _getRecurringExpensesCollection(
    String userId,
  ) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('recurring_expenses')
        .withConverter<RecurringExpense>(
          fromFirestore: (snapshots, _) =>
              RecurringExpense.fromMap(snapshots.data()!, snapshots.id),
          toFirestore: (expense, _) => expense.toMap(),
        );
  }

  Future<void> addRecurringExpense(
    String userId,
    RecurringExpense expense,
  ) async {
    await _getRecurringExpensesCollection(userId).add(expense);
  }

  Future<void> restoreRecurringExpense(
    String userId,
    RecurringExpense expense,
  ) async {
    if (expense.id != null) {
      await _getRecurringExpensesCollection(userId)
          .doc(expense.id)
          .set(expense);
    } else {
      await addRecurringExpense(userId, expense);
    }
  }

  Stream<List<RecurringExpense>> getRecurringExpensesStream(String userId) {
    return _getRecurringExpensesCollection(userId)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => doc.data()).toList());
  }

  Future<void> updateRecurringExpense(
    String userId,
    RecurringExpense expense,
  ) async {
    await _getRecurringExpensesCollection(userId)
        .doc(expense.id)
        .update(expense.toMap());
  }

  Future<void> deleteRecurringExpense(String userId, String expenseId) async {
    await _getRecurringExpensesCollection(userId).doc(expenseId).delete();
  }
}

final recurringExpenseRepositoryProvider = Provider<RecurringExpenseRepository>(
  (ref) => RecurringExpenseRepository(),
);
