import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:passfin/core/models/supplier_model.dart';
import 'package:passfin/core/search/search_normalizer.dart';
import 'package:passfin/features/suppliers/repository/supplier_repository.dart';
import 'package:passfin/features/trash/repository/trash_repository.dart';

class SupplierViewModel extends ChangeNotifier {
  final SupplierRepository _repository;
  final TrashRepository _trashRepository;

  SupplierViewModel({
    SupplierRepository? repository,
    TrashRepository? trashRepository,
  }) : _repository = repository ?? SupplierRepository(),
       _trashRepository = trashRepository ?? TrashRepository();

  List<Supplier> _allSuppliers = [];
  bool _isLoading = false;
  StreamSubscription? _suppliersSubscription;
  String? _listeningUserId;
  bool _isListening = false;
  bool _hasLoadError = false;
  bool _isOffline = false;

  List<Supplier> get allSuppliers => _allSuppliers;

  String _searchQuery = '';

  String get searchQuery => _searchQuery;

  void setSearchQuery(String query) {
    _searchQuery = SearchNormalizer.normalize(query);
    notifyListeners();
  }

  List<Supplier> get filteredSuppliers {
    if (_searchQuery.isEmpty) return _allSuppliers;
    return _allSuppliers.where((s) {
      final name = SearchNormalizer.normalize(s.name);
      final rep = SearchNormalizer.normalize(s.representativeName ?? '');
      final phone = SearchNormalizer.normalize(s.phoneNumber ?? '');
      final email = SearchNormalizer.normalize(s.email ?? '');
      return name.contains(_searchQuery) ||
          rep.contains(_searchQuery) ||
          phone.contains(_searchQuery) ||
          email.contains(_searchQuery);
    }).toList();
  }

  bool get isLoading => _isLoading;
  bool get hasLoadError => _hasLoadError;
  bool get isOffline => _isOffline;

  List<String> get userSupplierPhotos => _allSuppliers
      .map((supp) => supp.photoPath)
      .whereType<String>()
      .where((path) => path.isNotEmpty)
      .toSet()
      .toList();

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void listenToSuppliers(String userId) {
    if (_isListening && _listeningUserId == userId) {
      return;
    }

    if (_listeningUserId != userId) {
      _allSuppliers = [];
      _searchQuery = '';
    }
    _listeningUserId = userId;

    _setLoading(true);
    _hasLoadError = false;
    _isOffline = false;
    _suppliersSubscription?.cancel();
    _suppliersSubscription = _repository
        .getSuppliersStreamForUser(userId)
        .listen(
          (suppliers) {
            if (_listeningUserId != userId) return;
            _allSuppliers = suppliers;
            _hasLoadError = false;
            _isOffline = false;
            _allSuppliers.sort(
              (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
            );
            _setLoading(false);
          },
          onError: (Object error) {
            if (_listeningUserId != userId) return;
            _hasLoadError = true;
            _isOffline =
                error is FirebaseException &&
                (error.code == 'unavailable' ||
                    error.code == 'network-request-failed');
            _isListening = false;
            _setLoading(false);
          },
        );
    _isListening = true;
  }

  Future<void> retryListenToSuppliers(String userId) async {
    await _suppliersSubscription?.cancel();
    _suppliersSubscription = null;
    _isListening = false;
    listenToSuppliers(userId);
  }

  Future<void> addSupplier({
    required String userId,
    required String name,
    String? representativeName,
    String? email,
    String? phoneNumber,
    String? photoPath,
    String? notes,
  }) async {
    final newSupplier = Supplier(
      name: name,
      representativeName: representativeName,
      email: email,
      phoneNumber: phoneNumber,
      photoPath: photoPath,
      notes: notes,
    );
    await _repository.addSupplier(userId, newSupplier);
  }

  Future<void> updateSupplier({
    required String userId,
    required Supplier originalSupplier,
    required String name,
    String? representativeName,
    String? email,
    String? phoneNumber,
    String? photoPath,
    String? notes,
  }) async {
    final updatedSupplier = Supplier(
      id: originalSupplier.id,
      name: name,
      representativeName: representativeName,
      email: email,
      phoneNumber: phoneNumber,
      photoPath: photoPath,
      notes: notes,
    );
    await _repository.updateSupplier(userId, updatedSupplier);
  }

  Future<void> deleteSupplier(String userId, String supplierId) async {
    final supplier = _allSuppliers
        .where((item) => item.id == supplierId)
        .firstOrNull;
    await _trashRepository.move(
      userId,
      collection: 'suppliers',
      ids: [supplierId],
      title: supplier?.name ?? 'Fornecedor',
    );
  }

  Future<void> restoreSupplier(String userId, Supplier supplier) async {
    await _repository.restoreSupplier(userId, supplier);
  }

  void clearData() {
    _suppliersSubscription?.cancel();
    _allSuppliers = [];
    _isListening = false;
    _listeningUserId = null;
    _isLoading = false;
    _searchQuery = '';
    _hasLoadError = false;
    _isOffline = false;
    notifyListeners();
  }

  @visibleForTesting
  void setSuppliersForTesting(List<Supplier> suppliers) {
    _allSuppliers = suppliers;
    notifyListeners();
  }

  @override
  void dispose() {
    _suppliersSubscription?.cancel();
    super.dispose();
  }
}

final supplierViewModelProvider = ChangeNotifierProvider<SupplierViewModel>(
  (ref) => SupplierViewModel(repository: ref.read(supplierRepositoryProvider)),
);
