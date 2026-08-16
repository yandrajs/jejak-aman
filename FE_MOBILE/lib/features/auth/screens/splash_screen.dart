import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/colors.dart';
import '../../../app/theme/spacing.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/storage_keys.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/services/storage_service.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    _controller.forward();
    _navigate();
  }

  Future<void> _navigate() async {
    await Future<void>.delayed(AppConstants.splashDuration);
    if (!mounted) return;

    final prefs = await StorageService.init();
    final onboardingDone =
        prefs.getBool(StorageKeys.onboardingCompleted) ?? false;
    final isLoggedIn = prefs.getJson(StorageKeys.userProfile) != null;
    final isOfflineMode = prefs.getBool(StorageKeys.offlineMode) ?? false;

    if (!mounted) return;

    if (!onboardingDone) {
      context.go(RouteNames.onboarding);
    } else if (isLoggedIn || isOfflineMode) {
      context.go(RouteNames.home);
    } else {
      context.go(RouteNames.login);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _MountainOutline())),
          Positioned.fill(
            child: SafeArea(
              child: Column(
                children: [
                  const Spacer(flex: 3),
                  // Logo (dari app icon) — konsisten di seluruh app.
                  FadeTransition(
                    opacity: _fade,
                    child: SlideTransition(
                      position: _slide,
                      child: SizedBox(
                        width: 160,
                        height: 160,
                        child: Image.asset(
                          'assets/images/icon.png',
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.terrain,
                            size: 72,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.stackLg),
                  FadeTransition(
                    opacity: _fade,
                    child: const Text(
                      'JejakAman',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 38,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.8,
                        height: 1.1,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.stackSm),
                  FadeTransition(
                    opacity: _fade,
                    child: const Text(
                      'Teman Aman di Setiap Jejak',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.primaryFixedDim,
                        fontSize: 16,
                        height: 1.4,
                      ),
                    ),
                  ),
                  const Spacer(flex: 3),
                  // Indikator loading kecil di bawah.
                  FadeTransition(
                    opacity: _fade,
                    child: SizedBox(
                      width: 56,
                      height: 56,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: AppColors.secondaryFixed,
                        backgroundColor: AppColors.surfaceVariant.withValues(
                          alpha: 0.35,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.stackLg),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Jalur gunung tipis di latar belakang (lebih rapi dari siluet tebal).
class _MountainOutline extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF002814).withValues(alpha: 0.18)
      ..style = PaintingStyle.fill;

    final back = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.82)
      ..quadraticBezierTo(
        size.width * 0.25,
        size.height * 0.6,
        size.width * 0.5,
        size.height * 0.78,
      )
      ..quadraticBezierTo(
        size.width * 0.75,
        size.height * 0.95,
        size.width,
        size.height * 0.72,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(back, paint);

    final front = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.9)
      ..quadraticBezierTo(
        size.width * 0.35,
        size.height * 0.68,
        size.width * 0.62,
        size.height * 0.86,
      )
      ..quadraticBezierTo(
        size.width * 0.85,
        size.height,
        size.width,
        size.height * 0.8,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(front, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
