import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../dashboard/presentation/dashboard_screen.dart';
import 'actividad_tab_screen.dart';
import 'inicio_tab_screen.dart';
import 'perfil_tab_screen.dart';

/// Shell principal post-login: Inicio | Módulos | Actividad | Perfil.
///
/// Conserva el estado de las pestañas con [IndexedStack].
/// Las rutas nombradas existentes y FCM siguen usando el Navigator raíz.
class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key, this.initialIndex = 0});

  /// Índice inicial (0 Inicio, 1 Módulos, 2 Actividad, 3 Perfil).
  final int initialIndex;

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  late int _currentIndex;

  static const _tabs = <_ShellTab>[
    _ShellTab(
      label: 'Inicio',
      icon: Icons.home_outlined,
      activeIcon: Icons.home,
      cupertinoIcon: CupertinoIcons.house,
      cupertinoActiveIcon: CupertinoIcons.house_fill,
    ),
    _ShellTab(
      label: 'Módulos',
      icon: Icons.grid_view_outlined,
      activeIcon: Icons.grid_view_rounded,
      cupertinoIcon: CupertinoIcons.square_grid_2x2,
      cupertinoActiveIcon: CupertinoIcons.square_grid_2x2_fill,
    ),
    _ShellTab(
      label: 'Actividad',
      icon: Icons.history_outlined,
      activeIcon: Icons.history,
      cupertinoIcon: CupertinoIcons.time,
      cupertinoActiveIcon: CupertinoIcons.time_solid,
    ),
    _ShellTab(
      label: 'Perfil',
      icon: Icons.person_outline,
      activeIcon: Icons.person,
      cupertinoIcon: CupertinoIcons.person,
      cupertinoActiveIcon: CupertinoIcons.person_fill,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, _tabs.length - 1);
  }

  void _selectTab(int index) {
    if (index == _currentIndex) return;
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final isIos = Theme.of(context).platform == TargetPlatform.iOS;

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          InicioTabScreen(onOpenModules: () => _selectTab(1)),
          const DashboardScreen(embeddedInShell: true),
          const ActividadTabScreen(),
          const PerfilTabScreen(),
        ],
      ),
      bottomNavigationBar: isIos
          ? _buildCupertinoBar(context)
          : _buildMaterialBar(context),
    );
  }

  Widget _buildMaterialBar(BuildContext context) {
    return NavigationBar(
      selectedIndex: _currentIndex,
      onDestinationSelected: _selectTab,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      destinations: [
        for (final tab in _tabs)
          NavigationDestination(
            icon: Icon(tab.icon),
            selectedIcon: Icon(tab.activeIcon),
            label: tab.label,
          ),
      ],
    );
  }

  Widget _buildCupertinoBar(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return CupertinoTabBar(
      currentIndex: _currentIndex,
      onTap: _selectTab,
      activeColor: AppColors.primaryForeground(isDark: isDark),
      inactiveColor: isDark
          ? AppColors.textSecondaryDark
          : AppColors.textSecondaryLight,
      backgroundColor:
          isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
      border: Border(
        top: BorderSide(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
          width: 0.5,
        ),
      ),
      items: [
        for (final tab in _tabs)
          BottomNavigationBarItem(
            icon: Icon(tab.cupertinoIcon),
            activeIcon: Icon(tab.cupertinoActiveIcon),
            label: tab.label,
          ),
      ],
    );
  }
}

class _ShellTab {
  const _ShellTab({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.cupertinoIcon,
    required this.cupertinoActiveIcon,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final IconData cupertinoIcon;
  final IconData cupertinoActiveIcon;
}

/// Etiquetas de pestaña (utilidad de pruebas / documentación).
abstract final class ShellTabs {
  static const inicio = 0;
  static const modulos = 1;
  static const actividad = 2;
  static const perfil = 3;

  static const labels = ['Inicio', 'Módulos', 'Actividad', 'Perfil'];

  static TextStyle? labelStyle(BuildContext context, {required bool selected}) {
    return TextStyle(
      fontFamily: AppTypography.fontDisplay,
      fontSize: 12,
      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      color: selected
          ? AppColors.primaryForegroundOf(context)
          : Theme.of(context).colorScheme.onSurfaceVariant,
    );
  }
}
