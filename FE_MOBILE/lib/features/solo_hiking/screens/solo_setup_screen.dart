import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/colors.dart';
import '../../../app/theme/radius.dart';
import '../../../app/theme/spacing.dart';
import '../../../core/routing/route_names.dart';
import '../../../data/models/safety_models.dart';
import '../../../data/models/solo_checkpoint.dart';
import '../../../services/safety/safety_monitor_service.dart';
import '../../../shared/components/headers/jejakaman_status_bar.dart';

/// Setup rencana pendakian solo: nama gunung + daftar checkpoint/pos dengan
/// prediksi waktu tiba. Jumlah checkpoint DINAMIS (tidak hardcode).
class SoloSetupScreen extends StatefulWidget {
  const SoloSetupScreen({super.key});

  @override
  State<SoloSetupScreen> createState() => _SoloSetupScreenState();
}

class _SoloSetupScreenState extends State<SoloSetupScreen> {
  final _mountainController = TextEditingController();
  final List<_CheckpointDraft> _posDrafts = [];
  final _CheckpointDraft _peakDraft = _CheckpointDraft(
    name: 'Puncak',
    isPeak: true,
  );
  bool _saving = false;

  /// Semua baris yang tampil: pos dinamis + Puncak selalu di paling akhir.
  List<_CheckpointDraft> get _allDrafts => [..._posDrafts, _peakDraft];

  @override
  void initState() {
    super.initState();
    _posDrafts.add(_CheckpointDraft(name: 'Pos 1'));
    // Jika sesi solo sudah ACTIVE (dari masuk sebelumnya/restart), langsung
    // kembali ke dashboard — jangan buat sesi kedua.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final safety = context.read<SafetyMonitorService>();
      if (safety.isSessionActive && safety.mode == HikingMode.solo) {
        context.go(RouteNames.soloDashboard);
      }
    });
  }

  @override
  void dispose() {
    _mountainController.dispose();
    super.dispose();
  }

  bool get _canStart =>
      _mountainController.text.trim().isNotEmpty &&
      _allDrafts.every((c) => c.name.trim().isNotEmpty && c.targetTime != null);

  Future<void> _pickTime(_CheckpointDraft draft) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: draft.targetTime ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
      helpText: 'Prediksi tiba — tanggal',
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(draft.targetTime ?? now),
      helpText: 'Prediksi tiba — jam',
    );
    if (time == null || !mounted) return;

    setState(() {
      draft.targetTime = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _start() async {
    if (!_canStart || _saving) return;
    setState(() => _saving = true);

    final inputs = [
      for (final c in _allDrafts)
        SoloCheckpointInput(name: c.name.trim(), targetTime: c.targetTime!),
    ];

    try {
      // Buat sesi + checkpoint dalam satu transaksi, lalu mulai runtime.
      final safety = context.read<SafetyMonitorService>();
      await safety.startSession(
        hikingMode: HikingMode.solo,
        name: _mountainController.text.trim(),
        soloCheckpoints: inputs,
      );
      // Progress checkpoint sudah dimuat di dalam startSession; refresh ulang
      // agar state UI pasti terbaru.
      if (!mounted) return;
      await safety.refreshSoloProgress();
      if (!mounted) return;
      context.go(RouteNames.soloDashboard);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: const JejakAmanStatusBar(
        showBack: true,
        centerTitle: 'Rencana Solo',
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.marginMobile),
        children: [
          const Text(
            'Siapkan Pendakian Solo',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            'Tentukan nama gunung dan prediksi waktu tiba di setiap pos. Jumlah pos bisa ditambah sesuai rute.',
            style: TextStyle(color: AppColors.onSurfaceVariant, height: 1.4),
          ),
          const SizedBox(height: AppSpacing.stackMd),
          const Text(
            'Nama Gunung',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _mountainController,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: 'cth: Gunung Semeru'),
          ),
          const SizedBox(height: AppSpacing.stackMd),
          const Text(
            'Checkpoint / Pos',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          const Text(
            'Pos bisa diisi bebas. Checkpoint terakhir selalu Puncak.',
            style: TextStyle(fontSize: 12, color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < _allDrafts.length; i++) ...[
            _CheckpointTile(
              draft: _allDrafts[i],
              number: i + 1,
              isPeak: _allDrafts[i].isPeak,
              onPickTime: () => _pickTime(_allDrafts[i]),
              onRemove: !_allDrafts[i].isPeak && _posDrafts.length > 1
                  ? () => setState(() => _posDrafts.removeAt(i))
                  : null,
            ),
            const SizedBox(height: 8),
          ],
          TextButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Tambah Pos'),
            onPressed: () => setState(() {
              _posDrafts.add(
                _CheckpointDraft(name: 'Pos ${_posDrafts.length + 1}'),
              );
            }),
          ),
          const SizedBox(height: AppSpacing.stackMd),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: _canStart ? _start : null,
              child: _saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Mulai Pendakian'),
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckpointDraft {
  _CheckpointDraft({required this.name, this.isPeak = false});

  String name;
  DateTime? targetTime;
  final bool isPeak;

  String get timeLabel {
    final t = targetTime;
    if (t == null) return 'Atur waktu';
    final hh = t.hour.toString().padLeft(2, '0');
    final mm = t.minute.toString().padLeft(2, '0');
    return '$hh:$mm • ${t.day}/${t.month}/${t.year}';
  }
}

class _CheckpointTile extends StatelessWidget {
  const _CheckpointTile({
    required this.draft,
    required this.number,
    required this.onPickTime,
    this.onRemove,
    this.isPeak = false,
  });

  final _CheckpointDraft draft;
  final int number;
  final VoidCallback onPickTime;
  final VoidCallback? onRemove;
  final bool isPeak;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isPeak
            ? AppColors.tertiaryContainer.withValues(alpha: 0.12)
            : AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: draft.targetTime == null
              ? AppColors.outlineVariant
              : isPeak
              ? AppColors.tertiary
              : AppColors.secondary.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (isPeak) ...[
                const Icon(Icons.flag, size: 18, color: AppColors.tertiary),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: isPeak
                    ? const Text(
                        'Puncak',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.tertiary,
                        ),
                      )
                    : TextField(
                        controller: TextEditingController(text: draft.name),
                        decoration: InputDecoration(
                          labelText: 'Pos $number',
                          hintText: 'cth: Pos 1 / Shelter 2',
                          isDense: true,
                          border: InputBorder.none,
                        ),
                        onChanged: (v) => draft.name = v,
                      ),
              ),
              if (onRemove != null)
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: 'Hapus',
                  onPressed: onRemove,
                ),
            ],
          ),
          const SizedBox(height: 4),
          OutlinedButton.icon(
            icon: const Icon(Icons.schedule, size: 16),
            label: Text(
              '${draft.targetTime == null ? 'Set target tiba' : draft.timeLabel}',
            ),
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
            ),
            onPressed: onPickTime,
          ),
        ],
      ),
    );
  }
}
