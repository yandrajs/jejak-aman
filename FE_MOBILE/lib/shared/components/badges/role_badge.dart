import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';

class RoleBadge extends StatelessWidget {
  const RoleBadge({super.key, required this.role});

  final String role;

  Color get _color {
    switch (role.toLowerCase()) {
      case 'leader':
        return AppColors.primary;
      case 'guide':
        return AppColors.info;
      default:
        return AppColors.secondary;
    }
  }

  String get _label {
    switch (role.toLowerCase()) {
      case 'leader':
        return 'Ketua';
      case 'guide':
        return 'Pemandu';
      default:
        return 'Anggota';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _color.withValues(alpha: 0.3)),
      ),
      child: Text(
        _label,
        style: TextStyle(
          color: _color,
          fontWeight: FontWeight.w600,
          fontSize: 11,
        ),
      ),
    );
  }
}
