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
  late final Animation<double> _logoFade;
  late final Animation<Offset> _logoSlide;
  late final Animation<double> _titleFade;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _taglineFade;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _logoFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
    );
    _logoSlide = Tween<Offset>(begin: const Offset(0, 0.12), end: Offset.zero)
        .animate(CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
    ));

    _titleFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.25, 0.7, curve: Curves.easeOut),
    );
    _titleSlide = Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero)
        .animate(CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.25, 0.7, curve: Curves.easeOut),
    ));

    _taglineFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.45, 1.0, curve: Curves.easeOut),
    );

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
          Positioned.fill(
            child: CustomPaint(painter: _MountainSilhouettePainter()),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.marginMobile,
              ),
              child: Column(
                children: [
                  const Spacer(flex: 2),
                  FadeTransition(
                    opacity: _logoFade,
                    child: SlideTransition(
                      position: _logoSlide,
                      child: Container(
                        width: 180,
                        height: 180,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.22),
                              blurRadius: 28,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(14),
                        child: CustomPaint(painter: _LogoPinPainter()),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.stackMd),
                  FadeTransition(
                    opacity: _titleFade,
                    child: SlideTransition(
                      position: _titleSlide,
                      child: const Text(
                        'JejakAman',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 40,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.8,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.stackSm),
                  FadeTransition(
                    opacity: _taglineFade,
                    child: Text(
                      'Tetap Terhubung. Tetap Aman.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.primaryFixedDim,
                        fontSize: 18,
                        height: 1.55,
                      ),
                    ),
                  ),
                  const Spacer(flex: 2),
                  FadeTransition(
                    opacity: _taglineFade,
                    child: Column(
                      children: [
                        SizedBox(
                          width: 48,
                          height: 4,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              backgroundColor:
                                  AppColors.surfaceVariant.withValues(alpha: 0.35),
                              color: AppColors.secondaryFixed,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'MEMUAT...',
                          style: TextStyle(
                            color: AppColors.primaryFixedDim.withValues(alpha: 0.75),
                            fontSize: 12,
                            letterSpacing: 2.4,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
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

class _LogoPinPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final pinPath = Path()
      ..moveTo(size.width * 0.5, size.height * 0.94)
      ..quadraticBezierTo(
        size.width * 0.1,
        size.height * 0.58,
        size.width * 0.1,
        size.height * 0.4,
      )
      ..arcToPoint(
        Offset(size.width * 0.9, size.height * 0.4),
        radius: Radius.circular(size.width * 0.4),
        clockwise: true,
      )
      ..quadraticBezierTo(
        size.width * 0.9,
        size.height * 0.58,
        size.width * 0.5,
        size.height * 0.94,
      )
      ..close();

    final fill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF2E6A41), Color(0xFF14532D)],
      ).createShader(Offset.zero & size);
    canvas.drawPath(pinPath, fill);

    canvas.drawCircle(
      Offset(size.width * 0.5, size.height * 0.36),
      size.width * 0.17,
      Paint()..color = const Color(0xFFF97316),
    );

    final peaks = Path()
      ..moveTo(size.width * 0.24, size.height * 0.58)
      ..lineTo(size.width * 0.38, size.height * 0.34)
      ..lineTo(size.width * 0.5, size.height * 0.5)
      ..lineTo(size.width * 0.62, size.height * 0.3)
      ..lineTo(size.width * 0.76, size.height * 0.58)
      ..close();
    canvas.drawPath(
      peaks,
      Paint()..color = Colors.white.withValues(alpha: 0.95),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MountainSilhouettePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final back = Paint()..color = const Color(0xFF002814).withValues(alpha: 0.22);
    final backPath = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.78)
      ..lineTo(size.width * 0.18, size.height * 0.62)
      ..lineTo(size.width * 0.36, size.height * 0.74)
      ..lineTo(size.width * 0.55, size.height * 0.52)
      ..lineTo(size.width * 0.75, size.height * 0.7)
      ..lineTo(size.width, size.height * 0.58)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(backPath, back);

    final front = Paint()..color = const Color(0xFF002814).withValues(alpha: 0.38);
    final frontPath = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.86)
      ..lineTo(size.width * 0.22, size.height * 0.68)
      ..lineTo(size.width * 0.4, size.height * 0.8)
      ..lineTo(size.width * 0.62, size.height * 0.58)
      ..lineTo(size.width * 0.82, size.height * 0.76)
      ..lineTo(size.width, size.height * 0.64)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(frontPath, front);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
