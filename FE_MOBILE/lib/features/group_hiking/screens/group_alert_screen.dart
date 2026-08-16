import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/colors.dart';
import '../../../app/theme/radius.dart';
import '../../../app/theme/spacing.dart';
import '../../../core/routing/route_names.dart';
import '../../../services/safety/safety_monitor_service.dart';

class GroupAlertScreen extends StatelessWidget {
  const GroupAlertScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final safety = context.watch<SafetyMonitorService>();
    final member = safety.alertMember;

    return Scaffold(
      backgroundColor: Colors.black54,
      body: Center(
        child: Container(
          margin: const EdgeInsets.all(AppSpacing.marginMobile),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.xxl),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.notifications_active,
                  size: 40,
                  color: AppColors.error,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Anggota Tidak Aman',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                member == null
                    ? 'Tidak ada peringatan aktif saat ini.'
                    : '${member.name} tidak terdeteksi via Safety Connection.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              if (member != null)
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () {
                      context.pop();
                      context.push('${RouteNames.memberDetail}/${member.id}');
                    },
                    child: const Text('Lihat Detail Anggota'),
                  ),
                ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton(
                  onPressed: () {
                    safety.markAlertHandled();
                    context.pop();
                  },
                  child: const Text('Tutup Alarm'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
