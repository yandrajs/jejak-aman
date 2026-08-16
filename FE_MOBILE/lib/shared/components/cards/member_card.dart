import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/models/member_model.dart';
import '../../../core/utils/formatters.dart';
import '../badges/battery_badge.dart';
import '../badges/ble_status_badge.dart';
import '../badges/role_badge.dart';

class MemberCard extends StatelessWidget {
  const MemberCard({super.key, required this.member, this.onTap});

  final MemberModel member;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                backgroundImage: member.avatarUrl != null
                    ? NetworkImage(member.avatarUrl!)
                    : null,
                child: member.avatarUrl == null
                    ? Text(
                        member.name.isNotEmpty
                            ? member.name[0].toUpperCase()
                            : '?',
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            member.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        RoleBadge(role: member.role),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      Formatters.distance(member.distanceMeters),
                      style: TextStyle(
                        color: AppColors.neutralDark.withValues(alpha: 0.6),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  BleStatusBadge(status: member.bleStatus, compact: true),
                  const SizedBox(height: 6),
                  BatteryBadge(level: member.batteryLevel),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
