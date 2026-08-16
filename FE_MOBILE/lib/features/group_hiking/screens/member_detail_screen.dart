import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/colors.dart';
import '../../../app/theme/radius.dart';
import '../../../app/theme/spacing.dart';
import '../../../core/routing/route_names.dart';
import '../../../data/models/safety_models.dart';
import '../../../services/safety/safety_monitor_service.dart';
import '../../../shared/components/headers/jejakaman_status_bar.dart';
import '../widgets/group_map_view.dart';

class MemberDetailScreen extends StatelessWidget {
  const MemberDetailScreen({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context) {
    final safety = context.watch<SafetyMonitorService>();
    final matches = safety.members.where((m) => m.id == memberId).toList();

    if (matches.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Anggota')),
        body: const Center(child: Text('Anggota tidak ditemukan.')),
      );
    }

    final selected = matches.first;
    final accent = switch (selected.status) {
      SafetyStatus.unknown => AppColors.outline,
      SafetyStatus.safe || SafetyStatus.approaching => AppColors.secondary,
      SafetyStatus.outOfRange || SafetyStatus.warning => AppColors.warning,
      SafetyStatus.notDetected => AppColors.error,
    };
    final now = DateTime.now();

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: const JejakAmanStatusBar(
        showBack: true,
        centerTitle: 'Detail Anggota',
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.marginMobile),
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: accent.withValues(alpha: 0.15),
                child: Icon(Icons.person, color: accent, size: 32),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      selected.isLocal
                          ? '${selected.name} (Anda)'
                          : selected.name,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      selected.isLeader
                          ? 'HOST'
                          : selected.isLocal
                          ? 'Anda'
                          : 'MEMBER',
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      selected.isLocal
                          ? 'Perangkat ini — tidak dipantau BLE'
                          : selected.status.connectionLabel,
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: AppRadius.pill,
                ),
                child: Text(
                  selected.isLocal ? 'Aman' : selected.status.shortLabel,
                  style: TextStyle(color: accent, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          GroupMapView(members: [selected], height: 200),
          const SizedBox(height: 16),
          _InfoRow(
            label: 'Status',
            value: selected.isLocal ? 'Aman' : selected.status.label,
          ),
          _InfoRow(
            label: 'Last location',
            value: selected.lastLocation == null
                ? 'Belum ada lokasi'
                : '${selected.lastLocation!.latitude.toStringAsFixed(5)}, '
                      '${selected.lastLocation!.longitude.toStringAsFixed(5)}',
          ),
          _InfoRow(
            label: 'Last update',
            value: selected.formatLastLocationAge(now),
          ),
          _InfoRow(
            label: 'Proximity',
            value: selected.isLocal || selected.distanceMeters <= 0
                ? 'Tidak dipantau'
                : '${selected.distanceMeters.toStringAsFixed(1)} m (estimasi RSSI)',
          ),
          _InfoRow(
            label: 'Device ID',
            value: selected.deviceId ?? 'Belum terdaftar',
          ),
          const SizedBox(height: 20),
          TextButton(
            onPressed: () => context.push(RouteNames.sos),
            child: const Text('Buka SOS'),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: AppColors.onSurfaceVariant),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
