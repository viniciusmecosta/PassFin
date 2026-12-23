import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:passfin/core/models/expense_category_model.dart';
import 'package:passfin/core/utils/string_extensions.dart';
import 'package:passfin/features/category/repository/category_repository.dart';

class CategoryViewModel extends ChangeNotifier {
  final CategoryRepository _repository;

  CategoryViewModel({CategoryRepository? repository})
    : _repository = repository ?? CategoryRepository();

  List<ExpenseCategory> _categories = [];
  bool _isLoading = false;
  String? _errorMessage;

  List<ExpenseCategory> get categories => _categories;
  List<ExpenseCategory> get activeCategories =>
      categories.where((category) => !category.isArchived).toList();

  bool get isLoading => _isLoading;
  bool get isInitialLoading => _isLoading && _categories.isEmpty;
  String? get errorMessage => _errorMessage;

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  Future<void> fetchCategories(String userId) async {
    _errorMessage = null;
    _setLoading(true);
    try {
      _categories = await _repository.getCategoriesForUser(userId);
      _categories.sort(
        (a, b) => a.name.withoutDiacritics.toLowerCase().compareTo(
          b.name.withoutDiacritics.toLowerCase(),
        ),
      );
    } catch (_) {
      _errorMessage = 'Não foi possível carregar as categorias.';
    } finally {
      _setLoading(false);
    }
  }

  Future<void> addCategory(String userId, ExpenseCategory category) async {
    await _repository.addCategory(userId, category);
    await fetchCategories(userId);
  }

  Future<void> updateCategory(String userId, ExpenseCategory category) async {
    await _repository.updateCategory(userId, category);
    await fetchCategories(userId);
  }

  Future<void> deleteCategory(String userId, String categoryId) async {
    await _repository.deleteCategory(userId, categoryId);
    await fetchCategories(userId);
  }

  Future<void> restoreCategory(String userId, ExpenseCategory category) async {
    await _repository.restoreCategory(userId, category);
    await fetchCategories(userId);
  }

  ExpenseCategory? getCategoryById(String? id) {
    if (id == null) return null;
    try {
      return _categories.firstWhere((cat) => cat.id == id);
    } catch (e) {
      return null;
    }
  }

  void clearData() {
    _categories = [];
    _errorMessage = null;
    notifyListeners();
  }
}

final categoryViewModelProvider = ChangeNotifierProvider<CategoryViewModel>(
  (ref) => CategoryViewModel(),
);
