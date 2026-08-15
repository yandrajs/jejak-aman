import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/colors.dart';
import '../../../core/routing/route_names.dart';

/// Persistent bottom nav from uiux (Home / Hiking / History / Settings).
class JejakAmanBottomNav extends StatelessWidget {
  const JejakAmanBottomNav({super.key, required this.selectedIndex});

  final int selectedIndex;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: selectedIndex,
      height: 72,
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.secondaryContainer,
      onDestinationSelected: (i) {
        switch (i) {
          case 0:
            context.go(RouteNames.home);
          case 1:
            context.go(RouteNames.modeSelection);
          case 2:
            context.go(RouteNames.history);
          case 3:
            context.go(RouteNames.settings);
        }
      },
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home),
          label: 'Home',
        ),
        NavigationDestination(
          icon: Icon(Icons.terrain_outlined),
          selectedIcon: Icon(Icons.terrain),
          label: 'Hiking',
        ),
        NavigationDestination(
          icon: Icon(Icons.history),
          label: 'History',
        ),
        NavigationDestination(
          icon: Icon(Icons.settings_outlined),
          selectedIcon: Icon(Icons.settings),
          label: 'Settings',
        ),
      ],
    );
  }
}
