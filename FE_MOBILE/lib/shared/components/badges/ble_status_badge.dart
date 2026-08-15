import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/models/ble_status.dart';

class BleStatusBadge extends StatelessWidget {
  const BleStatusBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  final BleStatus status;
  final bool compact;

  Color get _color {
    switch (status) {
      case BleStatus.connected:
        return AppColors.bleConnected;
      case BleStatus.searching:
        return AppColors.bleSearching;
      case BleStatus.disconnected:
        return AppColors.bleDisconnected;
    }
  }

  IconData get _icon {
    switch (status) {
      case BleStatus.connected:
        return Icons.bluetooth_connected;
      case BleStatus.searching:
        return Icons.bluetooth_searching;
      case BleStatus.disconnected:
        return Icons.bluetooth_disabled;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 12,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon, size: compact ? 14 : 16, color: _color),
          if (!compact) ...[
            const SizedBox(width: 6),
            Text(
              status.label,
              style: TextStyle(
                color: _color,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
