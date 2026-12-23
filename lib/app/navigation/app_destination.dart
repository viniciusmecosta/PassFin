import 'package:material_ui/material_ui.dart';

enum AppDestination {
  dashboard(
    id: 'dashboard',
    label: 'Painel',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
  ),
  expenses(
    id: 'expenses',
    label: 'Lançamentos',
    icon: Icons.receipt_long_outlined,
    selectedIcon: Icons.receipt_long_rounded,
  ),
  credentials(
    id: 'credentials',
    label: 'Credenciais',
    icon: Icons.key_outlined,
    selectedIcon: Icons.vpn_key_rounded,
  ),
  documents(
    id: 'documents',
    label: 'Documentos',
    icon: Icons.folder_outlined,
    selectedIcon: Icons.folder_copy_rounded,
  ),
  suppliers(
    id: 'suppliers',
    label: 'Fornecedores',
    icon: Icons.storefront_outlined,
    selectedIcon: Icons.storefront_rounded,
  ),
  profile(
    id: 'profile',
    label: 'Perfil',
    icon: Icons.person_outline_rounded,
    selectedIcon: Icons.person_rounded,
  );

  final String id;
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  const AppDestination({
    required this.id,
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  static List<AppDestination> getAvailable({
    required bool enableSuppliers,
    List<String> hiddenIds = const [],
    List<String> order = const [],
  }) {
    final available =
        [
              AppDestination.dashboard,
              AppDestination.expenses,
              AppDestination.credentials,
              AppDestination.documents,
              if (enableSuppliers) AppDestination.suppliers,
              AppDestination.profile,
            ]
            .where(
              (destination) =>
                  destination == AppDestination.expenses ||
                  destination == AppDestination.credentials ||
                  !hiddenIds.contains(destination.id),
            )
            .toList();
    final positions = {for (var i = 0; i < order.length; i++) order[i]: i};
    available.sort((a, b) {
      final aIndex = positions[a.id] ?? values.indexOf(a) + order.length;
      final bIndex = positions[b.id] ?? values.indexOf(b) + order.length;
      return aIndex.compareTo(bIndex);
    });
    return available;
  }
}
