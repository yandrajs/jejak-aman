import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';

class SafetyTimerWidget extends StatefulWidget {
  const SafetyTimerWidget({
    super.key,
    required this.totalDuration,
    this.onExpired,
    this.onCheckIn,
  });

  final Duration totalDuration;
  final VoidCallback? onExpired;
  final VoidCallback? onCheckIn;

  @override
  State<SafetyTimerWidget> createState() => _SafetyTimerWidgetState();
}

class _SafetyTimerWidgetState extends State<SafetyTimerWidget> {
  late Duration _remaining;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _remaining = widget.totalDuration;
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_remaining.inSeconds <= 0) {
          widget.onExpired?.call();
          _timer?.cancel();
        } else {
          _remaining = _remaining - const Duration(seconds: 1);
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  double get _progress =>
      1 - (_remaining.inSeconds / widget.totalDuration.inSeconds);

  @override
  Widget build(BuildContext context) {
    final isUrgent = _remaining.inMinutes < 5;

    return Card(
      color: isUrgent ? AppColors.tertiary.withValues(alpha: 0.08) : null,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(
              'Check-in Keamanan Berikutnya',
              style: TextStyle(
                color: AppColors.neutralDark.withValues(alpha: 0.7),
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: 140,
              height: 140,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 140,
                    height: 140,
                    child: CircularProgressIndicator(
                      value: _progress,
                      strokeWidth: 8,
                      backgroundColor: AppColors.neutralDark.withValues(
                        alpha: 0.08,
                      ),
                      color: isUrgent ? AppColors.tertiary : AppColors.primary,
                    ),
                  ),
                  Text(
                    Formatters.countdown(_remaining),
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: isUrgent ? AppColors.tertiary : AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
            if (widget.onCheckIn != null) ...[
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: widget.onCheckIn,
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Saya Aman'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
