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

class SoloSetupScreen extends StatefulWidget {
  const SoloSetupScreen({super.key});

  @override
  State<SoloSetupScreen> createState() => _SoloSetupScreenState();
}

class _SoloSetupScreenState extends State<SoloSetupScreen> {
  final _destination = TextEditingController();
  bool _inactivityAlert = true;
  int _checkIntervalMin = 30;

  @override
  void dispose() {
    _destination.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    try {
      await context.read<SafetyMonitorService>().startSession(hikingMode: HikingMode.solo, name: _destination.text);
      if (!mounted) return;
      context.push(RouteNames.soloDashboard);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: const JejakAmanStatusBar(showBack: true, centerTitle: 'Solo Setup'),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.marginMobile),
        children: [
          const Text(
            'Siapkan Pendakian Solo',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            'Konfigurasi safety check dan tujuan sebelum memulai sesi offline.',
            style: TextStyle(color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.stackMd),
          const Text('Tujuan', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(controller: _destination, decoration: const InputDecoration(hintText: 'Nama tujuan pendakian')),
          const SizedBox(height: 16),
          const Text('Rencana Rute', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.outlineVariant),
            ),
            child: const Row(
              children: [
                Icon(Icons.map_outlined, color: AppColors.secondary),
                SizedBox(width: 12),
                Expanded(
                  child: Text('Peta perangkat · menunggu GPS'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Deteksi tidak bergerak'),
            subtitle: const Text('Minta safety check jika tidak ada pergerakan'),
            value: _inactivityAlert,
            activeThumbColor: AppColors.secondary,
            onChanged: (v) => setState(() => _inactivityAlert = v),
          ),
          const SizedBox(height: 8),
          const Text('Interval Safety Check', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [15, 30, 45, 60].map((m) {
              final selected = _checkIntervalMin == m;
              return ChoiceChip(
                label: Text('$m mnt'),
                selected: selected,
                onSelected: (_) => setState(() => _checkIntervalMin = m),
                selectedColor: AppColors.secondaryContainer,
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          const Text('Kontak Darurat', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const CircleAvatar(
              backgroundColor: AppColors.primaryContainer,
              child: Icon(Icons.person, color: AppColors.onPrimaryContainer),
            ),
            title: const Text('Kontak tersimpan di perangkat'),
            subtitle: const Text('Kelola kontak di Pengaturan → Kontak Darurat'),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: _start,
              child: const Text('Mulai Sesi'),
            ),
          ),
        ],
      ),
    );
  }
}
