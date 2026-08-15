import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/colors.dart';
import '../../../app/theme/spacing.dart';
import '../../../services/safety/safety_monitor_service.dart';

/// Shared status header matching uiux TopAppBar pattern.
class JejakAmanStatusBar extends StatelessWidget implements PreferredSizeWidget {
  const JejakAmanStatusBar({
    super.key,
    this.showBrand = true,
    this.centerTitle,
    this.trailing,
    this.leading,
    this.showBack = false,
  });

  final bool showBrand;
  final String? centerTitle;
  final Widget? trailing;
  final Widget? leading;
  final bool showBack;

  @override
  Size get preferredSize => const Size.fromHeight(AppSpacing.touchTargetMin);

  @override
  Widget build(BuildContext context) {
    final safety = context.watch<SafetyMonitorService>();
    return Material(
      color: AppColors.surface,
      child: SafeArea(
        bottom: false,
        child: Container(
          height: AppSpacing.touchTargetMin,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.marginMobile),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.outlineVariant)),
          ),
          child: Row(
            children: [
              leading ?? (showBack
                  ? IconButton(
                      icon: const Icon(Icons.arrow_back),
                      tooltip: 'Kembali',
                      padding: EdgeInsets.zero,
                      onPressed: () => context.pop(),
                    )
                  : null) ??
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.cloud_off_outlined, size: 20, color: AppColors.outline),
                      SizedBox(width: 6),
                      Text(
                        'OFFLINE',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: AppColors.outline,
                        ),
                      ),
                    ],
                  ),
              Expanded(
                child: centerTitle != null
                    ? Text(
                        centerTitle!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: AppColors.secondary,
                        ),
                      )
                    : showBrand
                        ? const Text(
                            'JejakAman',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: AppColors.secondary,
                            ),
                          )
                        : const SizedBox.shrink(),
              ),
              trailing ??
                  Text(
                    'GPS • ${safety.battery}%',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
