import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/models/hiking_history_model.dart';

class HistoryCard extends StatelessWidget {
  const HistoryCard({super.key, required this.history, this.onTap});

  final HikingHistoryModel history;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: AppColors.primary.withValues(alpha: 0.1),
          child: Icon(
            history.mode == 'group' ? Icons.groups : Icons.hiking,
            color: AppColors.primary,
          ),
        ),
        title: Text(
          history.mountainName,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${history.startedAt.day}/${history.startedAt.month}/${history.startedAt.year} • '
          '${history.distanceKm.toStringAsFixed(1)} km • '
          '${history.durationHours.toStringAsFixed(1)} jam',
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            history.status,
            style: const TextStyle(
              color: AppColors.success,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
