import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/core/services/atomic_write.dart';
import 'package:passfin/core/models/document_model.dart';

class DocumentRepository {
  final FirebaseFirestore? _customFirestore;

  DocumentRepository({FirebaseFirestore? firestore})
    : _customFirestore = firestore;

  FirebaseFirestore get firestore =>
      _customFirestore ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _userRef(String userId) =>
      firestore.collection('users').doc(userId);

  CollectionReference<Document> getDocumentsCollection(String userId) {
    return firestore
        .collection('users')
        .doc(userId)
        .collection('documents')
        .withConverter<Document>(
          fromFirestore: (snapshots, _) =>
              Document.fromMap(snapshots.data()!, snapshots.id),
          toFirestore: (document, _) => document.toMap(),
        );
  }

  String reserveDocumentId(String userId) =>
      getDocumentsCollection(userId).doc().id;

  Future<void> addDocument(String userId, Document document) async {
    await getDocumentsCollection(userId).doc(document.id).set(document);
  }

  Stream<List<Document>> getDocumentsStream(String userId) {
    return getDocumentsCollection(userId)
        .orderBy('documentName')
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => doc.data()).toList());
  }

  Future<List<Document>> getDocumentsForUser(String userId) async {
    final querySnapshot = await getDocumentsCollection(userId)
        .orderBy('documentName')
        .get();
    return querySnapshot.docs.map((doc) => doc.data()).toList();
  }

  Future<void> updateDocument(String userId, Document document) async {
    await getDocumentsCollection(userId)
        .doc(document.id)
        .update(document.toMap());
  }

  Future<void> updateDocumentWithCleanup(
    String userId,
    Document document,
    List<String> driveIds,
  ) async {
    final batch = firestore.batch();
    batch.update(
      getDocumentsCollection(userId).doc(document.id),
      document.toMap(),
    );
    if (driveIds.isNotEmpty) {
      batch.update(_userRef(userId), {
        'pendingDocumentAttachmentCleanup': FieldValue.arrayUnion(driveIds),
      });
    }
    await batch.commit();
  }

  Future<List<String>> getPendingAttachmentCleanup(String userId) async {
    final snapshot = await _userRef(userId).get();
    final value = snapshot.data()?['pendingDocumentAttachmentCleanup'];
    return value is List ? value.whereType<String>().toList() : [];
  }

  Future<Set<String>> getReferencedAttachmentIds(String userId) async {
    final snapshot = await getDocumentsCollection(userId)
        .get(const GetOptions(source: Source.server));
    final trashSnapshot = await _userRef(userId)
        .collection('trash')
        .get(const GetOptions(source: Source.server));
    final referenced = <String>{
      for (final doc in snapshot.docs)
        for (final attachment in doc.data().attachments) attachment.driveId,
    };
    for (final entry in trashSnapshot.docs) {
      if (entry.data()['collection'] != 'documents') continue;
      for (final record in entry.data()['records'] as List<dynamic>? ?? []) {
        if (record is! Map) continue;
        final data = record['data'];
        if (data is! Map) continue;
        for (final attachment in data['attachments'] as List<dynamic>? ?? []) {
          if (attachment is Map && attachment['driveId'] is String) {
            referenced.add(attachment['driveId'] as String);
          }
        }
      }
    }
    return referenced;
  }

  Future<void> acknowledgeAttachmentCleanup(
    String userId,
    String driveId,
  ) async {
    await _userRef(userId).update({
      'pendingDocumentAttachmentCleanup': FieldValue.arrayRemove([driveId]),
    });
  }

  Future<void> deleteDocument(String userId, String documentId) async {
    await getDocumentsCollection(userId).doc(documentId).delete();
  }

  Future<List<Document>> getDocumentFamily(String userId, String rootId) async {
    final collection = getDocumentsCollection(userId);
    final roots = await getServerOrCache(
      collection.where(FieldPath.documentId, isEqualTo: rootId),
    );
    final versions = await getServerOrCache(
      collection.where('originalDocumentId', isEqualTo: rootId),
    );
    final byId = <String, Document>{
      for (final snapshot in roots.docs) snapshot.id: snapshot.data(),
      for (final snapshot in versions.docs) snapshot.id: snapshot.data(),
    };
    return byId.values.toList();
  }

  Future<void> deleteDocumentsWithCleanup(
    String userId,
    List<String> documentIds,
    List<String> driveIds,
  ) async {
    if (documentIds.length + (driveIds.isNotEmpty ? 1 : 0) > 500) {
      throw StateError('O histórico excede o limite de uma operação.');
    }
    final batch = firestore.batch();
    final collection = getDocumentsCollection(userId);
    for (final id in documentIds) {
      batch.delete(collection.doc(id));
    }
    if (driveIds.isNotEmpty) {
      batch.update(_userRef(userId), {
        'pendingDocumentAttachmentCleanup': FieldValue.arrayUnion(driveIds),
      });
    }
    await batch.commit();
  }
}

final documentRepositoryProvider = Provider<DocumentRepository>(
  (ref) => DocumentRepository(),
);
