import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/colors.dart';
import '../../../app/theme/spacing.dart';
import '../../../services/safety/safety_monitor_service.dart';

/// Shared status header: brand (logo + name) on the left, empty center,
/// current menu name on the right.
class JejakAmanStatusBar extends StatelessWidget
    implements PreferredSizeWidget {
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
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.marginMobile,
          ),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.outlineVariant)),
          ),
          child: Row(
            children: [
              // LEFT: back button (if needed) then logo + brand.
              leading ??
                  (showBack
                      ? IconButton(
                          icon: const Icon(Icons.arrow_back),
                          tooltip: 'Kembali',
                          padding: EdgeInsets.zero,
                          onPressed: () => context.pop(),
                        )
                      : const SizedBox.shrink()),
              if (showBrand) ...[
                const SizedBox(width: 4),
                _BrandLogo(),
                const SizedBox(width: 8),
                const Flexible(
                  child: Text(
                    'JejakAman',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryContainer,
                    ),
                  ),
                ),
              ],
              // CENTER: deliberately empty — brand lives on the left.
              const Expanded(child: SizedBox.shrink()),
              // RIGHT: current menu name (or custom trailing).
              trailing ??
                  Text(
                    centerTitle ?? 'GPS • ${safety.battery}%',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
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

/// Brand logo (app icon) without a wrapper background.
class _BrandLogo extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/icon.png',
      width: 32,
      height: 32,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) =>
          const Icon(Icons.terrain, size: 24, color: AppColors.primary),
    );
  }
}
