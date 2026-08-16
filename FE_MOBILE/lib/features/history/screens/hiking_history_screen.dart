import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/colors.dart';
import '../../../app/theme/radius.dart';
import '../../../app/theme/spacing.dart';
import '../../../data/local/local_safety_repository.dart';
import '../../../data/models/safety_models.dart';
import '../../../shared/components/headers/jejakaman_bottom_nav.dart';
import '../../../shared/components/headers/jejakaman_status_bar.dart';

class HikingHistoryScreen extends StatefulWidget {
  const HikingHistoryScreen({super.key});

  @override
  State<HikingHistoryScreen> createState() => _HikingHistoryScreenState();
}

class _HikingHistoryScreenState extends State<HikingHistoryScreen> {
  String _filter = 'All';
  List<HikingHistoryItem> _items = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = context.read<LocalSafetyRepository>();
    final items = await repo.listHistory();
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = _items.where((h) {
      if (_filter == 'Solo') return h.mode == HikingMode.solo;
      if (_filter == 'Group') return h.mode == HikingMode.group;
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: const JejakAmanStatusBar(centerTitle: 'Riwayat'),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.marginMobile),
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'History',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryFixed.withValues(alpha: 0.25),
                    borderRadius: AppRadius.pill,
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.storage, size: 16, color: AppColors.primary),
                      SizedBox(width: 4),
                      Text(
                        'Local SQLite',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: ['All', 'Solo', 'Group'].map((f) {
                final selected = _filter == f;
                return ChoiceChip(
                  label: Text(f),
                  selected: selected,
                  onSelected: (_) => setState(() => _filter = f),
                  selectedColor: AppColors.secondaryContainer,
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 48),
                child: Center(
                  child: Text(
                    'Belum ada riwayat lokal. Mulai sesi hiking untuk menyimpan jejak.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              ...items.map(
                (h) => _HistoryCard(
                  item: h,
                  onDelete: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: const Text('Hapus riwayat?'),
                        content: const Text(
                          'Riwayat pendakian ini akan dihapus dari perangkat.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () =>
                                Navigator.pop(dialogContext, false),
                            child: const Text('Batal'),
                          ),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(dialogContext, true),
                            child: const Text('Hapus'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true) {
                      if (!context.mounted) return;
                      await context.read<LocalSafetyRepository>().deleteHistory(
                        h.id,
                      );
                      await _load();
                    }
                  },
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: const JejakAmanBottomNav(selectedIndex: 2),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.item, required this.onDelete});

  final HikingHistoryItem item;
  final VoidCallback onDelete;

  Color get _tone => switch (item.outcome) {
    HikingSafetyOutcome.safe => AppColors.secondary,
    HikingSafetyOutcome.warning => AppColors.warning,
    HikingSafetyOutcome.critical => AppColors.error,
  };

  IconData get _icon => switch (item.outcome) {
    HikingSafetyOutcome.safe => Icons.check_circle,
    HikingSafetyOutcome.warning => Icons.warning,
    HikingSafetyOutcome.critical => Icons.error,
  };

  String _fmtDuration(Duration d) {
    if (d.inHours > 0) {
      return '${d.inHours}h ${d.inMinutes % 60}m';
    }
    return '${d.inMinutes}m';
  }

  String _fmtDate(DateTime d) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            right: 0,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_icon, color: _tone),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Hapus riwayat',
                  onPressed: onDelete,
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.mountainName,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                _fmtDate(item.date),
                style: const TextStyle(
                  color: AppColors.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 16,
                runSpacing: 10,
                children: [
                  _Meta(Icons.timer, _fmtDuration(item.duration)),
                  _Meta(
                    Icons.route,
                    '${item.distanceKm.toStringAsFixed(2)} km',
                  ),
                  _Meta(
                    item.mode == HikingMode.group ? Icons.group : Icons.person,
                    item.mode == HikingMode.group
                        ? 'Group (${item.memberCount ?? '-'})'
                        : 'Solo',
                  ),
                  _Meta(_icon, item.outcomeLabel, color: _tone),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta(this.icon, this.text, {this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: color ?? AppColors.outline),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(
            fontWeight: color != null ? FontWeight.w600 : FontWeight.w400,
            color: color ?? AppColors.onSurface,
          ),
        ),
      ],
    );
  }
}
