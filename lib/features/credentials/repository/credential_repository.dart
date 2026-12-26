import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/core/services/atomic_write.dart';
import 'package:passfin/core/models/credential_model.dart';
import 'package:passfin/core/models/folder_model.dart';

class CredentialRepository {
  final FirebaseFirestore? _customFirestore;

  CredentialRepository({FirebaseFirestore? firestore})
    : _customFirestore = firestore;

  FirebaseFirestore get _firestore =>
      _customFirestore ?? FirebaseFirestore.instance;

  CollectionReference<Credential> _getCredentialsCollection(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('credentials')
        .withConverter<Credential>(
          fromFirestore: (snapshots, _) =>
              Credential.fromMap(snapshots.data()!, snapshots.id),
          toFirestore: (credential, _) => credential.toMap(),
        );
  }

  CollectionReference<Folder> _getFoldersCollection(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('folders')
        .withConverter<Folder>(
          fromFirestore: (snapshots, _) =>
              Folder.fromMap(snapshots.data()!, snapshots.id),
          toFirestore: (folder, _) => folder.toMap(),
        );
  }

  String reserveCredentialId(String userId) =>
      _getCredentialsCollection(userId).doc().id;

  Future<void> addCredential(String userId, Credential credential) async {
    _validateId(credential);
    await _getCredentialsCollection(userId).doc(credential.id).set(credential);
  }

  Future<void> restoreCredential(String userId, Credential credential) async {
    await addCredential(userId, credential);
  }

  Stream<List<Credential>> getCredentialsStreamForUser(String userId) {
    final querySnapshot = _getCredentialsCollection(userId)
        .orderBy('location')
        .snapshots();
    return querySnapshot.map(
      (snapshot) => snapshot.docs.map((doc) => doc.data()).toList(),
    );
  }

  Future<List<Credential>> getCredentialsForUser(String userId) async {
    final querySnapshot = await _getCredentialsCollection(userId)
        .orderBy('location')
        .get();
    return querySnapshot.docs.map((doc) => doc.data()).toList();
  }

  Future<void> updateCredential(String userId, Credential credential) async {
    _validateId(credential);
    await _getCredentialsCollection(userId)
        .doc(credential.id)
        .update(credential.toMap());
  }

  void _validateId(Credential credential) {
    if (credential.id == null || credential.id!.isEmpty) {
      throw ArgumentError('Reserve o ID da credencial antes de criptografar.');
    }
  }

  Future<void> deleteCredential(String userId, String credentialId) async {
    await _getCredentialsCollection(userId).doc(credentialId).delete();
  }

  Stream<List<Folder>> getFoldersStreamForUser(String userId) {
    final querySnapshot = _getFoldersCollection(userId)
        .orderBy('name')
        .snapshots();
    return querySnapshot.map(
      (snapshot) => snapshot.docs.map((doc) => doc.data()).toList(),
    );
  }

  Future<void> addFolder(String userId, Folder folder) async {
    await _getFoldersCollection(userId).add(folder);
  }

  Future<void> deleteFolder(String userId, String folderId) async {
    final credentials = await getServerOrCache(
      _getCredentialsCollection(userId).where('folder_id', isEqualTo: folderId),
    );
    final writes = <Future<void>>[];
    var offset = 0;
    while (true) {
      final batch = _firestore.batch();
      final page = credentials.docs.skip(offset).take(450);
      for (final doc in page) {
        batch.update(doc.reference, {'folder_id': null});
      }
      offset += 450;
      final isLast = offset >= credentials.docs.length;
      if (isLast) batch.delete(_getFoldersCollection(userId).doc(folderId));
      writes.add(batch.commit());
      if (isLast) break;
    }
    await Future.wait(writes);
  }
}

final credentialRepositoryProvider = Provider<CredentialRepository>(
  (ref) => CredentialRepository(),
);
