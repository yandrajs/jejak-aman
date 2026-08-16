import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/colors.dart';
import '../../../app/theme/radius.dart';
import '../../../app/theme/spacing.dart';
import '../../../core/routing/route_names.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../services/safety/safety_monitor_service.dart';
import '../../../shared/components/headers/jejakaman_bottom_nav.dart';
import '../../../shared/components/headers/jejakaman_status_bar.dart';

class HomeDashboardScreen extends StatelessWidget {
  const HomeDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final safety = context.watch<SafetyMonitorService>();
    final user = context.watch<AuthProvider>().user;
    final firstName = user?.name.trim().split(' ').first ?? 'Pendaki';

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: const JejakAmanStatusBar(centerTitle: 'Beranda'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.marginMobile,
          AppSpacing.stackMd,
          AppSpacing.marginMobile,
          28,
        ),
        children: [
          Text(
            'Halo, $firstName!',
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            'Siap mendaki hari ini?',
            style: TextStyle(fontSize: 18, color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.stackLg),
          InkWell(
            onTap: () => context.push(RouteNames.modeSelection),
            borderRadius: BorderRadius.circular(AppRadius.xl),
            child: Container(
              constraints: const BoxConstraints(minHeight: 160),
              padding: const EdgeInsets.all(AppSpacing.stackMd),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(AppRadius.xl),
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.landscape_outlined, color: Colors.white, size: 48),
                  SizedBox(height: 12),
                  Text(
                    'Mulai Pendakian',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Aktifkan pelacakan rute & SOS',
                    style: TextStyle(
                      color: AppColors.primaryFixedDim,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.stackMd),
          const Text(
            'PILIH MODE',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
              fontSize: 14,
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.stackSm),
          Row(
            children: [
              Expanded(
                child: _ModeTile(
                  icon: Icons.person,
                  label: 'Solo Mode',
                  selected: true,
                  onTap: () => context.push(RouteNames.soloSetup),
                ),
              ),
              const SizedBox(width: AppSpacing.gutter),
              Expanded(
                child: _ModeTile(
                  icon: Icons.group_outlined,
                  label: 'Group Mode',
                  onTap: () => context.push(RouteNames.groupMode),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.stackMd),
          const Text(
            'AKSES CEPAT',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
              fontSize: 14,
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.stackSm),
          Row(
            children: [
              Expanded(
                child: _QuickTile(
                  icon: Icons.map,
                  label: 'Peta Offline',
                  color: AppColors.secondary,
                  onTap: () => context.push(RouteNames.offlineMap),
                ),
              ),
              const SizedBox(width: AppSpacing.gutter),
              Expanded(
                child: _QuickTile(
                  icon: Icons.history,
                  label: 'Riwayat',
                  color: AppColors.tertiary,
                  onTap: () => context.push(RouteNames.history),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Center(
            child: Text(
              safety.offlineStatus,
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: const JejakAmanBottomNav(selectedIndex: 0),
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        height: 100,
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLowest,
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.outlineVariant,
            width: selected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 32,
              color: selected ? AppColors.primary : AppColors.onSurface,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: selected ? AppColors.primary : AppColors.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        height: 64,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color,
              child: Icon(icon, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
