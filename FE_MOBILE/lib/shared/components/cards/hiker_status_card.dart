import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';

class HikerStatusCard extends StatelessWidget {
  const HikerStatusCard({
    super.key,
    required this.elevation,
    required this.speed,
    required this.duration,
    this.isSafe = true,
  });

  final double elevation;
  final double speed;
  final Duration duration;
  final bool isSafe;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isSafe ? Icons.check_circle : Icons.warning_amber,
                  color: isSafe ? AppColors.success : AppColors.warning,
                ),
                const SizedBox(width: 8),
                Text(
                  isSafe ? 'Status Aman' : 'Perlu Perhatian',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _StatItem(
                  icon: Icons.terrain,
                  label: 'Elevasi',
                  value: '${elevation.toStringAsFixed(0)} m',
                ),
                _StatItem(
                  icon: Icons.speed,
                  label: 'Kecepatan',
                  value: '${speed.toStringAsFixed(1)} km/j',
                ),
                _StatItem(
                  icon: Icons.timer,
                  label: 'Durasi',
                  value: Formatters.duration(duration),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: AppColors.primary, size: 22),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          Text(
            label,
            style: TextStyle(
              color: AppColors.neutralDark.withValues(alpha: 0.5),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
