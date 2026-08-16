import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';

class SOSButton extends StatefulWidget {
  const SOSButton({super.key, required this.onTriggered, this.size = 120});

  final VoidCallback onTriggered;
  final double size;

  @override
  State<SOSButton> createState() => _SOSButtonState();
}

class _SOSButtonState extends State<SOSButton>
    with SingleTickerProviderStateMixin {
  bool _isPressed = false;
  double _progress = 0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _startHold(),
      onTapUp: (_) => _cancelHold(),
      onTapCancel: _cancelHold,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.tertiary,
          boxShadow: [
            BoxShadow(
              color: AppColors.tertiary.withValues(
                alpha: _isPressed ? 0.6 : 0.3,
              ),
              blurRadius: _isPressed ? 24 : 12,
              spreadRadius: _isPressed ? 4 : 0,
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (_isPressed)
              SizedBox(
                width: widget.size - 8,
                height: widget.size - 8,
                child: CircularProgressIndicator(
                  value: _progress,
                  strokeWidth: 4,
                  color: Colors.white,
                  backgroundColor: Colors.white24,
                ),
              ),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.emergency,
                  color: Colors.white,
                  size: widget.size * 0.28,
                ),
                const SizedBox(height: 4),
                Text(
                  'SOS',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: widget.size * 0.18,
                    letterSpacing: 2,
                  ),
                ),
                if (!_isPressed)
                  Text(
                    'Tahan',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: widget.size * 0.1,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _startHold() {
    setState(() {
      _isPressed = true;
      _progress = 0;
    });

    const steps = 30;
    final stepDuration = AppConstants.sosLongPressDuration ~/ steps;
    var step = 0;

    Future.doWhile(() async {
      await Future<void>.delayed(stepDuration);
      if (!mounted || !_isPressed) return false;
      step++;
      setState(() => _progress = step / steps);
      if (step >= steps) {
        widget.onTriggered();
        _cancelHold();
        return false;
      }
      return true;
    });
  }

  void _cancelHold() {
    if (!mounted) return;
    setState(() {
      _isPressed = false;
      _progress = 0;
    });
  }
}
