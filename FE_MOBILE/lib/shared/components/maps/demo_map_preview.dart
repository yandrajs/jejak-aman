import 'package:flutter/material.dart';

import '../../../app/theme/colors.dart';
import '../../../app/theme/radius.dart';
import '../../../data/models/safety_models.dart';

/// Demo / Offline Map Preview — clearly labeled, not claiming real offline tiles.
class DemoMapPreview extends StatelessWidget {
  const DemoMapPreview({
    super.key,
    this.track = const [],
    this.showSafeBadge = true,
    this.safetyLabel = 'AMAN',
    this.child,
  });

  final List<GpsPoint> track;
  final bool showSafeBadge;
  final String safetyLabel;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _TopoMapPainter(track: track)),
          Positioned(
            left: 12,
            top: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: 0.92),
                borderRadius: AppRadius.pill,
                border: Border.all(color: AppColors.outlineVariant),
              ),
              child: const Text(
                'Peta perangkat · menunggu GPS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ),
          ),
          if (showSafeBadge)
            Positioned(
              top: 12,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 28),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.secondaryContainer,
                    borderRadius: AppRadius.pill,
                    border: Border.all(color: AppColors.secondary),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.check_circle,
                        color: AppColors.onSecondaryContainer,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        safetyLabel,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: AppColors.onSecondaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ?child,
          Positioned(
            right: 16,
            bottom: 16,
            child: Material(
              color: AppColors.surface,
              shape: const CircleBorder(
                side: BorderSide(color: AppColors.outlineVariant),
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () {},
                child: const SizedBox(
                  width: 48,
                  height: 48,
                  child: Icon(Icons.my_location, color: AppColors.onSurface),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopoMapPainter extends CustomPainter {
  _TopoMapPainter({required this.track});

  final List<GpsPoint> track;

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = const Color(0xFFE8F0E4);
    canvas.drawRect(Offset.zero & size, bg);

    final contour = Paint()
      ..color = const Color(0xFF9DB39A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var i = 1; i <= 8; i++) {
      final r = size.shortestSide * (0.08 * i);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.width * 0.55, size.height * 0.42),
          width: r * 1.6,
          height: r,
        ),
        contour,
      );
    }

    final trail = Paint()
      ..color = AppColors.error
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    final path = Path();
    if (track.length >= 2) {
      for (var i = 0; i < track.length; i++) {
        final t = i / (track.length - 1);
        final x = size.width * (0.2 + t * 0.55);
        final y = size.height * (0.75 - t * 0.45 + (i.isEven ? 0.02 : -0.02));
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
    }
    canvas.drawPath(path, trail);

    final pin = Paint()..color = AppColors.onSurface;
    if (track.isNotEmpty) {
      canvas.drawCircle(Offset(size.width * 0.7, size.height * 0.3), 7, pin);
      canvas.drawCircle(
        Offset(size.width * 0.7, size.height * 0.3),
        3.5,
        Paint()..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TopoMapPainter oldDelegate) =>
      oldDelegate.track.length != track.length;
}
