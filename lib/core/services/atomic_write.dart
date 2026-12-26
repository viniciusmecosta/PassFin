import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:passfin/core/services/pending_write.dart';

typedef JsonReference = DocumentReference<Map<String, dynamic>>;
typedef JsonSnapshot = DocumentSnapshot<Map<String, dynamic>>;

abstract interface class AtomicWriter {
  Future<JsonSnapshot> get(JsonReference document);

  Future<JsonSnapshot?> tryGet(JsonReference document);

  void set(
    JsonReference document,
    Map<String, dynamic> data, {
    bool merge = false,
  });

  void update(JsonReference document, Map<String, dynamic> data);

  void delete(JsonReference document);
}

Future<bool> runAtomic(
  FirebaseFirestore firestore, {
  required JsonReference probe,
  required Future<void> Function(AtomicWriter writer) body,
}) async {
  if (await _isReachable(probe)) {
    await firestore.runTransaction(
      (transaction) => body(_TransactionWriter(transaction)),
    );
    return true;
  }
  final batch = firestore.batch();
  await body(_QueuedWriter(batch));
  queueWrite(batch.commit());
  return false;
}

Future<QuerySnapshot<T>> getServerOrCache<T>(Query<T> query) async =>
    await _whenOnline(
      () => query.get(const GetOptions(source: Source.server)),
    ) ??
    await query.get(const GetOptions(source: Source.cache));

Future<bool> _isReachable(JsonReference probe) async =>
    await _whenOnline(
      () => probe.get(const GetOptions(source: Source.server)),
    ) !=
    null;

Future<T?> _whenOnline<T extends Object>(Future<T> Function() read) async {
  try {
    return await read().timeout(const Duration(seconds: 3));
  } on TimeoutException {
    return null;
  } on FirebaseException catch (error) {
    if (error.code == 'unavailable') return null;
    rethrow;
  }
}

class _TransactionWriter implements AtomicWriter {
  final Transaction _transaction;

  const _TransactionWriter(this._transaction);

  @override
  Future<JsonSnapshot> get(JsonReference document) =>
      _transaction.get(document);

  @override
  Future<JsonSnapshot?> tryGet(JsonReference document) => get(document);

  @override
  void set(
    JsonReference document,
    Map<String, dynamic> data, {
    bool merge = false,
  }) => _transaction.set(document, data, SetOptions(merge: merge));

  @override
  void update(JsonReference document, Map<String, dynamic> data) =>
      _transaction.update(document, data);

  @override
  void delete(JsonReference document) => _transaction.delete(document);
}

class _QueuedWriter implements AtomicWriter {
  final WriteBatch _batch;

  const _QueuedWriter(this._batch);

  @override
  Future<JsonSnapshot> get(JsonReference document) async =>
      await tryGet(document) ??
      (throw StateError('Conecte-se à internet para concluir esta ação.'));

  @override
  Future<JsonSnapshot?> tryGet(JsonReference document) async {
    try {
      return await document.get(const GetOptions(source: Source.cache));
    } on FirebaseException catch (error) {
      if (error.code == 'unavailable') return null;
      rethrow;
    }
  }

  @override
  void set(
    JsonReference document,
    Map<String, dynamic> data, {
    bool merge = false,
  }) => _batch.set(document, data, SetOptions(merge: merge));

  @override
  void update(JsonReference document, Map<String, dynamic> data) =>
      _batch.update(document, data);

  @override
  void delete(JsonReference document) => _batch.delete(document);
}
