import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/colors.dart';
import '../../../app/theme/radius.dart';
import '../../../app/theme/spacing.dart';
import '../../../core/routing/route_names.dart';

/// Session action bar: Saya Aman + SOS (solo/group dashboards).
class SessionActionBar extends StatelessWidget {
  const SessionActionBar({super.key, this.onSayaAman, this.onSos});

  final VoidCallback? onSayaAman;

  /// Ketika disediakan, tombol SOS memanggil callback ini (mis. dialog
  /// konfirmasi). Default: buka halaman SOS.
  final VoidCallback? onSos;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.marginMobile,
        16,
        AppSpacing.marginMobile,
        16,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surfaceContainerHighest,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        border: Border(top: BorderSide(color: AppColors.primary, width: 2)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: _ActionButton(
                color: AppColors.secondary,
                icon: Icons.check_circle,
                label: 'Saya Aman',
                onTap:
                    onSayaAman ??
                    () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Safety check tercatat secara lokal.'),
                        ),
                      );
                    },
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _ActionButton(
                color: AppColors.error,
                icon: Icons.emergency_share,
                label: 'SOS',
                onTap: onSos ?? () => context.push(RouteNames.sos),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.color,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: AppRadius.button,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.button,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white, size: 28),
              const SizedBox(height: 4),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
