import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/colors.dart';
import '../../../app/theme/radius.dart';
import '../../../app/theme/spacing.dart';
import '../../../data/models/safety_models.dart';
import '../../../services/safety/safety_monitor_service.dart';
import '../../../shared/components/dialogs/sos_confirmation_modal.dart';
import '../../../shared/components/headers/jejakaman_status_bar.dart';

class SosScreen extends StatefulWidget {
  const SosScreen({super.key});

  @override
  State<SosScreen> createState() => _SosScreenState();
}

class _SosScreenState extends State<SosScreen> {
  Timer? _holdTimer;
  int _count = 0;

  void _startHold() {
    setState(() => _count = 3);
    _holdTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_count <= 1) {
        timer.cancel();
        _confirmAndTrigger();
        setState(() => _count = 0);
      } else {
        setState(() => _count--);
      }
    });
  }

  Future<void> _confirmAndTrigger() async {
    if (!mounted) return;
    final confirmed = await SosConfirmationModal.show(context);
    if (confirmed == true && mounted) {
      await context.read<SafetyMonitorService>().triggerSos();
    }
  }

  void _cancelHold() {
    _holdTimer?.cancel();
    if (_count != 0) setState(() => _count = 0);
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final safety = context.watch<SafetyMonitorService>();
    final active = safety.sosActive;
    final point = safety.gps.current;
    final now = DateTime.now();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const JejakAmanStatusBar(showBack: true, centerTitle: 'SOS'),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.marginMobile),
        children: [
          const SizedBox(height: 8),
          Center(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: AppColors.errorContainer,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.warning,
                size: 40,
                color: AppColors.onErrorContainer,
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Darurat',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: AppColors.error,
            ),
          ),
          const SizedBox(height: 12),
          if (active)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.errorContainer.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(AppRadius.xl),
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.3),
                ),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.notification_important, color: AppColors.error),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'SOS aktif dan dikirim ke grup serta kontak darurat. '
                      'Tahan tombol untuk mengirim ulang.',
                      style: TextStyle(
                        color: AppColors.onErrorContainer,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainer,
                borderRadius: BorderRadius.circular(AppRadius.xl),
                border: Border.all(color: AppColors.outlineVariant),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, color: AppColors.onSurfaceVariant),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Tekan dan tahan tombol SOS untuk mengirim sinyal darurat '
                      'ke grup dan kontak darurat.',
                      style: TextStyle(
                        color: AppColors.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 28),
          Center(
            child: GestureDetector(
              onLongPressStart: (_) => _startHold(),
              onLongPressEnd: (_) => _cancelHold(),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 240,
                    height: 240,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.error.withValues(alpha: 0.1),
                    ),
                  ),
                  Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.error.withValues(alpha: 0.18),
                    ),
                  ),
                  Container(
                    width: 168,
                    height: 168,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.error,
                      border: Border.all(
                        color: AppColors.errorContainer,
                        width: 4,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.error.withValues(alpha: 0.35),
                          blurRadius: 24,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.sos, color: Colors.white, size: 56),
                        Text(
                          _count > 0
                              ? '$_count'
                              : active
                              ? 'ACTIVE'
                              : 'SOS',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.error,
                borderRadius: AppRadius.pill,
              ),
              child: Text(
                active ? 'SOS LOCAL ACTIVE' : 'TEKAN 3 DETIK',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
            ),
          ),
          if (active) ...[
            const SizedBox(height: 12),
            const Text(
              'Lokasi tersimpan di perangkat. Data SOS siap digunakan saat koneksi tersedia.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            Center(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('SOS Telah Ditangani'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.secondary,
                ),
                onPressed: () async {
                  final resolved = await showDialog<bool>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: const Text('Tandai SOS selesai?'),
                      content: const Text(
                        'Status SOS akan diubah menjadi RESOLVED. Anda dapat mengirim SOS baru jika diperlukan.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext, false),
                          child: const Text('Batal'),
                        ),
                        ElevatedButton(
                          onPressed: () => Navigator.pop(dialogContext, true),
                          child: const Text('Selesaikan'),
                        ),
                      ],
                    ),
                  );
                  if (resolved == true && mounted) {
                    context.read<SafetyMonitorService>().resetSos();
                  }
                },
              ),
            ),
          ],
          const SizedBox(height: 28),
          if (safety.groupSos.isNotEmpty) ...[
            const Text(
              'SOS Grup Aktif',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
            ),
            const Divider(),
            for (final entry in safety.groupSos) _GroupSosTile(entry: entry),
            const SizedBox(height: 12),
          ],
          const Text(
            'Data Tersimpan',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
          ),
          const Divider(),
          _DataCard(
            icon: Icons.location_on,
            label: 'LOKASI GPS TERAKHIR',
            value: point == null
                ? 'Koordinat belum tersedia'
                : '${point.latitude.toStringAsFixed(4)}° S, ${point.longitude.toStringAsFixed(4)}° E',
            footer: point == null
                ? 'GPS belum mendapatkan fix'
                : 'Akurasi: ±${point.accuracy.toStringAsFixed(0)} meter',
          ),
          _DataCard(
            icon: Icons.schedule,
            label: 'WAKTU TERCATAT',
            value: TimeOfDay.fromDateTime(now).format(context),
            footer: '${now.day}/${now.month}/${now.year}',
          ),
          Row(
            children: [
              Expanded(
                child: _DataCard(
                  icon: Icons.battery_full,
                  label: 'SISA BATERAI',
                  value: '${safety.battery}%',
                  footerWidget: LinearProgressIndicator(
                    value: safety.battery / 100,
                    color: AppColors.secondary,
                    backgroundColor: AppColors.outlineVariant,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _DataCard(
                  icon: Icons.directions_walk,
                  label: 'MODE AKTIVITAS',
                  value: safety.mode.name.toUpperCase(),
                  footer: 'Kontak darurat mengikuti data perangkat.',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Kontak darurat tersimpan di perangkat.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.onSurfaceVariant,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupSosTile extends StatelessWidget {
  const _GroupSosTile({required this.entry});

  final GroupSosEntry entry;

  @override
  Widget build(BuildContext context) {
    final t = entry.occurredAt.toLocal();
    final time =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')} '
        '• ${t.day}/${t.month}/${t.year}';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.errorContainer.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.sos, color: AppColors.error, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.memberName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  time,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                if (entry.hasLocation)
                  Text(
                    '${entry.latitude!.toStringAsFixed(5)}, ${entry.longitude!.toStringAsFixed(5)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.onSurfaceVariant,
                    ),
                  )
                else
                  const Text(
                    'Lokasi belum tersedia',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.error,
              borderRadius: AppRadius.pill,
            ),
            child: const Text(
              'ACTIVE',
              style: TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DataCard extends StatelessWidget {
  const _DataCard({
    required this.icon,
    required this.label,
    required this.value,
    this.footer,
    this.footerWidget,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? footer;
  final Widget? footerWidget;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppColors.onSurfaceVariant),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    letterSpacing: 1,
                    color: AppColors.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          const Divider(height: 1),
          const SizedBox(height: 8),
          footerWidget ??
              Text(
                footer ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppColors.outline),
              ),
        ],
      ),
    );
  }
}
