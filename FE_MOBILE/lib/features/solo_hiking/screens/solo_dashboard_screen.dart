import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/colors.dart';
import '../../../app/theme/radius.dart';
import '../../../app/theme/spacing.dart';
import '../../../core/routing/route_names.dart';
import '../../../data/models/solo_checkpoint.dart';
import '../../../data/local/local_safety_repository.dart';
import '../../../services/safety/safety_monitor_service.dart';
import '../../../shared/components/dialogs/sos_confirmation_modal.dart';
import '../../../shared/components/headers/jejakaman_status_bar.dart';
import '../../../shared/components/headers/session_action_bar.dart';

class SoloDashboardScreen extends StatefulWidget {
  const SoloDashboardScreen({super.key});

  @override
  State<SoloDashboardScreen> createState() => _SoloDashboardScreenState();
}

class _SoloDashboardScreenState extends State<SoloDashboardScreen> {
  Timer? _uiTimer;
  bool _allDonePromptShown = false;

  @override
  void initState() {
    super.initState();
    _uiTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<SafetyMonitorService>().gps.start();
      context.read<SafetyMonitorService>().refreshSoloProgress();
    });
  }

  @override
  void dispose() {
    _uiTimer?.cancel();
    super.dispose();
  }

  Future<void> _markCurrentDone(SoloProgress progress) async {
    final current = progress.next;
    if (current == null) return;
    final repo = context.read<LocalSafetyRepository>();
    await repo.completeCheckpoint(current.id);
    await context.read<SafetyMonitorService>().refreshSoloProgress();
    await _maybePromptAllDone();
  }

  /// Konfirmasi SOS langsung dari dashboard (tanpa layar hold).
  Future<void> _confirmSos() async {
    final confirmed = await SosConfirmationModal.show(
      context,
      description:
          'Sinyal darurat akan dicatat di perangkat dan diteruskan ke kontak '
          'darurat melalui backend.',
    );
    if (confirmed != true || !mounted) return;
    await context.read<SafetyMonitorService>().triggerSos();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('SOS aktif. Data tersimpan di perangkat.'),
        ),
      );
    }
  }

  /// Buka sheet untuk mengubah prediksi waktu sebuah checkpoint.
  Future<void> _updatePrediction(SoloProgress progress) async {
    if (progress.checkpoints.isEmpty) return;
    if (progress.allCompleted) return;
    final target = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PredictionPickerSheet(checkpoints: progress.checkpoints),
    );
    if (target == null || !mounted) return;

    final parts = target.split('|');
    final cid = parts[0];
    final name = parts[1];
    final current = progress.checkpoints.firstWhere(
      (c) => c.id == cid,
      orElse: () => progress.checkpoints.first,
    );

    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: current.targetTime,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
      helpText: 'Prediksi baru — $name',
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current.targetTime),
      helpText: 'Prediksi baru — jam',
    );
    if (time == null || !mounted) return;

    final newTarget = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    await context.read<LocalSafetyRepository>().updateCheckpointTarget(
      current.id,
      newTarget,
    );
    await context.read<SafetyMonitorService>().refreshSoloProgress();
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Prediksi $name diperbarui.')));
    }
  }

  /// Prompt lembut saat semua checkpoint selesai (tidak dipaksa).
  Future<void> _maybePromptAllDone() async {
    final safety = context.read<SafetyMonitorService>();
    if (!safety.isSessionActive || _allDonePromptShown) return;
    final progress = safety.soloProgress;
    if (progress == null || !progress.allCompleted) return;
    _allDonePromptShown = true;

    final finish = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Semua checkpoint selesai'),
        content: const Text(
          'Kamu telah menyelesaikan seluruh rencana. Selesaikan pendakian sekarang?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Nanti'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Selesaikan'),
          ),
        ],
      ),
    );
    if (finish != true || !mounted) return;
    await safety.finishSession();
    if (mounted) context.go(RouteNames.history);
  }

  @override
  Widget build(BuildContext context) {
    final safety = context.watch<SafetyMonitorService>();
    final progress = safety.soloProgress;
    final next = progress?.next;
    final gps = safety.gps;

    return PopScope(
      canPop: !safety.isSessionActive,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !context.mounted || !safety.isSessionActive) return;
        final leave = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Pendakian masih berlangsung'),
            content: const Text(
              'Kembali tanpa mengakhiri pendakian? Sistem keselamatan tetap berjalan.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Tetap Mendaki'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Kembali'),
              ),
            ],
          ),
        );
        if (leave == true && context.mounted) {
          context.go(RouteNames.home);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.surface,
        appBar: const JejakAmanStatusBar(
          showBack: true,
          centerTitle: 'Solo Hiking',
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.marginMobile,
            AppSpacing.stackSm,
            AppSpacing.marginMobile,
            AppSpacing.stackMd,
          ),
          children: [
            // Header ringkas.
            const Text(
              'SOLO MODE',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
                fontSize: 12,
                color: AppColors.onSurfaceVariant,
              ),
            ),
            Text(
              safety.session.mountainName.isEmpty
                  ? 'Pendakian Solo'
                  : safety.session.mountainName,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.stackMd),

            // Checkpoint berikutnya + countdown.
            if (next != null)
              _NextCheckpointCard(
                checkpoint: next,
                remaining: next.targetTime.difference(DateTime.now()),
                onMarkDone: () => _markCurrentDone(progress!),
              )
            else if (progress != null && progress.allCompleted)
              const _CompletedCard()
            else
              const _WaitingCard(),

            const SizedBox(height: AppSpacing.stackMd),

            // Progress seluruh checkpoint.
            if (progress != null) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'PROGRESS',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.2,
                      fontSize: 12,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  if (!progress.allCompleted)
                    TextButton.icon(
                      icon: const Icon(Icons.schedule, size: 16),
                      label: const Text('Update Prediksi'),
                      onPressed: () => unawaited(_updatePrediction(progress)),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              _ProgressList(progress: progress),
              const SizedBox(height: AppSpacing.stackMd),
            ],

            // Statistik GPS (dipertahankan).
            const Text(
              'SESI',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
                fontSize: 12,
                color: AppColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            GridView.count(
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

            if (!safety.movementNormal) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => context.push(RouteNames.safetyCheck),
                child: const Text('Buka Safety Check'),
              ),
            ],

            const SizedBox(height: AppSpacing.stackMd),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.stop_circle_outlined),
                label: const Text('Selesaikan Pendakian'),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Selesaikan pendakian?'),
                      content: const Text(
                        'Track dan ringkasan akan disimpan di perangkat.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Batal'),
                        ),
                        ElevatedButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Selesaikan'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true && context.mounted) {
                    await safety.finishSession();
                    if (context.mounted) context.go(RouteNames.history);
                  }
                },
              ),
            ),
          ],
        ),
        bottomNavigationBar: SessionActionBar(
          onSayaAman: () {
            // Variabel closure `safety` dari build(); checkInSafe menulis event.
            unawaited(safety.checkInSafe());
            safety.setMovement(true);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Status AMAN tercatat.')),
            );
          },
          onSos: () => unawaited(_confirmSos()),
        ),
      ),
    );
  }
}

class _NextCheckpointCard extends StatelessWidget {
  const _NextCheckpointCard({
    required this.checkpoint,
    required this.remaining,
    required this.onMarkDone,
  });

  final SoloCheckpoint checkpoint;
  final Duration remaining;
  final VoidCallback onMarkDone;

  String get _countdownLabel {
    if (remaining.isNegative) {
      final late = remaining.abs();
      return 'Terlambat ${_h(late)} ${_m(late)}';
    }
    return '${_h(remaining)} jam ${_m(remaining)} menit lagi';
  }

  static String _h(Duration d) => d.inHours.toString().padLeft(2, '0');
  static String _m(Duration d) => (d.inMinutes % 60).toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final t = checkpoint.targetTime;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primaryContainer.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.primary, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'CHECKPOINT BERIKUTNYA',
            style: TextStyle(
              fontSize: 12,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w600,
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            checkpoint.name.toUpperCase(),
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            _countdownLabel,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: remaining.isNegative
                  ? AppColors.error
                  : AppColors.primaryContainer,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Prediksi tiba: ${_hhmm(t)} • ${t.day}/${t.month}/${t.year}',
            style: const TextStyle(color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Tandai Selesai'),
              onPressed: onMarkDone,
            ),
          ),
        ],
      ),
    );
  }

  static String _hhmm(DateTime t) {
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }
}

class _ProgressList extends StatelessWidget {
  const _ProgressList({required this.progress});

  final SoloProgress progress;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < progress.checkpoints.length; i++)
          _ProgressRow(
            checkpoint: progress.checkpoints[i],
            isNext: i == progress.nextIndex,
          ),
      ],
    );
  }
}

class _ProgressRow extends StatelessWidget {
  const _ProgressRow({required this.checkpoint, required this.isNext});

  final SoloCheckpoint checkpoint;
  final bool isNext;

  @override
  Widget build(BuildContext context) {
    final icon = switch (checkpoint.status) {
      SoloCheckpointStatus.completed => Icons.check_circle,
      SoloCheckpointStatus.current => Icons.play_circle,
      SoloCheckpointStatus.pending => Icons.radio_button_unchecked,
    };
    final color = switch (checkpoint.status) {
      SoloCheckpointStatus.completed => AppColors.secondary,
      SoloCheckpointStatus.current => AppColors.primary,
      SoloCheckpointStatus.pending => AppColors.outline,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isNext
            ? AppColors.surfaceContainerLow
            : AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: isNext ? AppColors.primary : AppColors.outlineVariant,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              checkpoint.name,
              style: TextStyle(
                fontSize: 16,
                fontWeight: isNext ? FontWeight.w700 : FontWeight.w500,
                color: checkpoint.status == SoloCheckpointStatus.pending
                    ? AppColors.onSurfaceVariant
                    : AppColors.onSurface,
              ),
            ),
          ),
          Text(
            '${checkpoint.targetTime.hour.toString().padLeft(2, '0')}:${checkpoint.targetTime.minute.toString().padLeft(2, '0')}',
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _CompletedCard extends StatelessWidget {
  const _CompletedCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.secondaryContainer.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.secondary),
      ),
      child: const Column(
        children: [
          Icon(Icons.emoji_events, color: AppColors.secondary, size: 40),
          SizedBox(height: 8),
          Text(
            'Semua checkpoint selesai!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 4),
          Text(
            'Selesaikan pendakian untuk mengakhiri sesi.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _WaitingCard extends StatelessWidget {
  const _WaitingCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: const Text(
        'Memuat rencana pendakian…',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.onSurfaceVariant),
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
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (unit != null) ...[
                const SizedBox(width: 4),
                Text(
                  unit!,
                  style: const TextStyle(color: AppColors.onSurfaceVariant),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet untuk memilih checkpoint yang ingin diubah prediksinya.
/// Mengembalikan `"<checkpointId>|<name>"` saat dipilih.
class _PredictionPickerSheet extends StatelessWidget {
  const _PredictionPickerSheet({required this.checkpoints});

  final List<SoloCheckpoint> checkpoints;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.marginMobile,
        16,
        AppSpacing.marginMobile,
        AppSpacing.marginMobile,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Pilih checkpoint untuk diubah prediksinya',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            for (final cp in checkpoints)
              if (!cp.isCompleted)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.schedule, color: AppColors.primary),
                  title: Text(cp.name),
                  subtitle: Text(
                    '${cp.targetTime.day}/${cp.targetTime.month}/${cp.targetTime.year} '
                    '${cp.targetTime.hour.toString().padLeft(2, '0')}:${cp.targetTime.minute.toString().padLeft(2, '0')}',
                  ),
                  onTap: () => Navigator.pop(context, '${cp.id}|${cp.name}'),
                ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
