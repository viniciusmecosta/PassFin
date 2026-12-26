import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:passfin/app/navigation/app_destination.dart';

class NavigationViewModel extends ChangeNotifier {
  AppDestination _currentDestination = AppDestination.dashboard;
  bool _enableSuppliers = false;
  List<String> _hiddenIds = const [];
  List<String> _order = const [];
  int _selectionRevision = 0;
  final Set<AppDestination> _tabsHandlingBack = {};

  AppDestination get currentDestination => _currentDestination;
  int get selectionRevision => _selectionRevision;

  void updateSuppliersAvailability(bool enabled) {
    updateAvailability(enableSuppliers: enabled);
  }

  List<AppDestination> get availableDestinations => AppDestination.getAvailable(
    enableSuppliers: _enableSuppliers,
    hiddenIds: _hiddenIds,
    order: _order,
  );

  void updateAvailability({
    required bool enableSuppliers,
    List<String> hiddenIds = const [],
    List<String> order = const [],
  }) {
    if (_enableSuppliers == enableSuppliers &&
        _sameList(_hiddenIds, hiddenIds) &&
        _sameList(_order, order)) {
      return;
    }
    _enableSuppliers = enableSuppliers;
    _hiddenIds = List.of(hiddenIds);
    _order = List.of(order);
    if (!availableDestinations.contains(_currentDestination)) {
      _currentDestination = availableDestinations.first;
      _selectionRevision++;
    }
    notifyListeners();
  }

  bool _sameList(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if (a[index] != b[index]) return false;
    }
    return true;
  }

  void navigateTo(AppDestination destination) {
    if (!availableDestinations.contains(destination)) return;
    if (_currentDestination != destination) {
      _currentDestination = destination;
      _selectionRevision++;
      notifyListeners();
    }
  }

  /// A tab sets this while it consumes system back itself (search, folder,
  /// selection). Does not notify, so it is safe to call during build.
  void setTabHandlesBack(AppDestination destination, bool handles) {
    if (handles) {
      _tabsHandlingBack.add(destination);
    } else {
      _tabsHandlingBack.remove(destination);
    }
  }

  bool tabHandlesBack(AppDestination destination) =>
      _tabsHandlingBack.contains(destination);

  void clearData({bool notify = true}) {
    _tabsHandlingBack.clear();
    _currentDestination = AppDestination.dashboard;
    _enableSuppliers = false;
    _hiddenIds = const [];
    _order = const [];
    _selectionRevision = 0;
    if (notify) {
      notifyListeners();
    }
  }
}

final navigationViewModelProvider = ChangeNotifierProvider<NavigationViewModel>(
  (ref) => NavigationViewModel(),
);
