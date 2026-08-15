import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/colors.dart';
import '../../../app/theme/radius.dart';
import '../../../core/routing/route_names.dart';
import '../../../data/models/safety_models.dart';
import '../../../services/safety/safety_monitor_service.dart';
import '../../../shared/components/headers/jejakaman_status_bar.dart';
import '../../../shared/components/headers/session_action_bar.dart';
import '../../../shared/components/maps/demo_map_preview.dart';

class SoloDashboardScreen extends StatefulWidget {
  const SoloDashboardScreen({super.key});

  @override
  State<SoloDashboardScreen> createState() => _SoloDashboardScreenState();
}

class _SoloDashboardScreenState extends State<SoloDashboardScreen> {
  Timer? _uiTimer;

  @override
  void initState() {
    super.initState();
    _uiTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<SafetyMonitorService>().gps.start();
    });
  }

  @override
  void dispose() {
    _uiTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final safety = context.watch<SafetyMonitorService>();
    final gps = safety.gps;
    final status = safety.movementNormal && safety.gpsActive
        ? SafetyStatus.safe
        : SafetyStatus.warning;

    return PopScope(
      canPop: !safety.isSessionActive,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !context.mounted || !safety.isSessionActive) return;
        final leave = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Pendakian masih berlangsung'),
            content: const Text('Kembali tanpa mengakhiri pendakian? Sistem keselamatan tetap berjalan.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Tetap Mendaki')),
              ElevatedButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Kembali')),
            ],
          ),
        );
        if (leave == true && context.mounted) context.pop();
      },
      child: Scaffold(
      backgroundColor: AppColors.surface,
      appBar: const JejakAmanStatusBar(showBack: true, centerTitle: 'Solo Hiking'),
      body: Column(
        children: [
          Expanded(
            child: DemoMapPreview(
              track: gps.track,
              safetyLabel: status.label,
              showSafeBadge: status == SafetyStatus.safe,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: GridView.count(
              shrinkWrap: true,
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.55,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _StatCard(
                  label: 'DURASI',
                  value: safety.formatDuration(gps.duration),
                ),
                _StatCard(
                  label: 'JARAK',
                  value: gps.distanceKm.toStringAsFixed(1),
                  unit: 'km',
                ),
                _StatCard(
                  label: 'KETINGGIAN',
                  value: gps.altitudeM.toStringAsFixed(0),
                  unit: 'm',
                ),
                _StatCard(
                  label: 'KECEPATAN',
                  value: gps.speedKmh.toStringAsFixed(1),
                  unit: 'km/h',
                ),
              ],
            ),
          ),
          if (!safety.movementNormal)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextButton(
                onPressed: () => context.push(RouteNames.safetyCheck),
                child: const Text('Buka Safety Check'),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.stop_circle_outlined),
                label: const Text('Selesaikan Pendakian'),
                onPressed: () async {
                  final ok = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
                    title: const Text('Selesaikan pendakian?'),
                    content: const Text('Track dan ringkasan akan disimpan di perangkat.'),
                    actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')), ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Selesaikan'))],
                  ));
                  if (ok == true && context.mounted) {
                    await safety.finishSession();
                    if (context.mounted) context.go(RouteNames.history);
                  }
                },
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SessionActionBar(
        onSayaAman: () {
          safety.setMovement(true);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Status AMAN tercatat secara lokal.')),
          );
        },
      ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value, this.unit});

  final String label;
  final String value;
  final String? unit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              letterSpacing: 1,
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const Spacer(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  value,
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (unit != null) ...[
                const SizedBox(width: 4),
                Text(unit!, style: const TextStyle(color: AppColors.onSurfaceVariant)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
