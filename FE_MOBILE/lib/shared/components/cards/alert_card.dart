import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/models/sos_alert_model.dart';

class AlertCard extends StatelessWidget {
  const AlertCard({super.key, required this.alert, this.onTap});

  final SosAlertModel alert;
  final VoidCallback? onTap;

  Color get _color {
    switch (alert.type) {
      case SosAlertType.manual:
        return AppColors.tertiary;
      case SosAlertType.lowBattery:
        return AppColors.warning;
      default:
        return AppColors.error;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: _color.withValues(alpha: 0.06),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: _color.withValues(alpha: 0.15),
          child: Icon(Icons.warning_amber_rounded, color: _color),
        ),
        title: Text(
          alert.typeLabel,
          style: TextStyle(fontWeight: FontWeight.w600, color: _color),
        ),
        subtitle: Text(
          '${alert.memberName}${alert.message != null ? ' • ${alert.message}' : ''}',
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}
