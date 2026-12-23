import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:passfin/core/models/supplier_model.dart';

class SupplierRepository {
  final FirebaseFirestore? _customFirestore;

  SupplierRepository({FirebaseFirestore? firestore})
      : _customFirestore = firestore;

  FirebaseFirestore get _firestore =>
      _customFirestore ?? FirebaseFirestore.instance;

  CollectionReference<Supplier> _getSuppliersCollection(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('suppliers')
        .withConverter<Supplier>(
          fromFirestore: (snapshots, _) =>
              Supplier.fromMap(snapshots.data()!, snapshots.id),
          toFirestore: (supplier, _) => supplier.toMap(),
        );
  }

  Future<void> addSupplier(String userId, Supplier supplier) async {
    await _getSuppliersCollection(userId).add(supplier);
  }

  Stream<List<Supplier>> getSuppliersStreamForUser(String userId) {
    final querySnapshot = _getSuppliersCollection(
      userId,
    ).orderBy('name').snapshots();
    return querySnapshot.map(
      (snapshot) => snapshot.docs.map((doc) => doc.data()).toList(),
    );
  }

  Future<void> updateSupplier(String userId, Supplier supplier) async {
    await _getSuppliersCollection(
      userId,
    ).doc(supplier.id).update(supplier.toMap());
  }

  Future<void> deleteSupplier(String userId, String supplierId) async {
    await _getSuppliersCollection(userId).doc(supplierId).delete();
  }
}

final supplierRepositoryProvider = Provider<SupplierRepository>(
  (ref) => SupplierRepository(),
);
