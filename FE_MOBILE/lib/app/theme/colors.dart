import 'package:flutter/material.dart';

/// Design tokens from uiux/jejakaman/DESIGN.md
abstract final class AppColors {
  static const Color primary = Color(0xFF003B1B);
  static const Color primaryContainer = Color(0xFF14532D);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color onPrimaryContainer = Color(0xFF87C695);
  static const Color primaryFixed = Color(0xFFB1F2BE);
  static const Color primaryFixedDim = Color(0xFF96D5A3);

  static const Color secondary = Color(0xFF006E2D);
  static const Color secondaryContainer = Color(0xFF7CF994);
  static const Color onSecondary = Color(0xFFFFFFFF);
  static const Color onSecondaryContainer = Color(0xFF007230);

  static const Color tertiary = Color(0xFF572200);
  static const Color tertiaryContainer = Color(0xFF7A3300);
  static const Color onTertiary = Color(0xFFFFFFFF);
  static const Color tertiaryFixedDim = Color(0xFFFFB690);

  static const Color error = Color(0xFFBA1A1A);
  static const Color errorContainer = Color(0xFFFFDAD6);
  static const Color onError = Color(0xFFFFFFFF);
  static const Color onErrorContainer = Color(0xFF93000A);

  static const Color surface = Color(0xFFF9F9FF);
  static const Color surfaceContainerLowest = Color(0xFFFFFFFF);
  static const Color surfaceContainerLow = Color(0xFFF1F3FF);
  static const Color surfaceContainer = Color(0xFFE9EDFF);
  static const Color surfaceContainerHigh = Color(0xFFE1E8FF);
  static const Color surfaceContainerHighest = Color(0xFFD9E2FC);
  static const Color surfaceDim = Color(0xFFD1DAF4);
  static const Color surfaceVariant = Color(0xFFD9E2FC);
  static const Color secondaryFixed = Color(0xFF7FFC97);

  static const Color onSurface = Color(0xFF121B2E);
  static const Color onSurfaceVariant = Color(0xFF404941);
  static const Color outline = Color(0xFF717970);
  static const Color outlineVariant = Color(0xFFC0C9BE);

  static const Color background = surface;
  static const Color onBackground = onSurface;

  // Semantic aliases used across existing widgets
  static const Color success = secondary;
  static const Color warning = Color(0xFFF97316);
  static const Color info = Color(0xFF2563EB);
  static const Color white = surfaceContainerLowest;
  static const Color neutralDark = onSurface;
  static const Color neutralLight = surface;
  static const Color bleConnected = secondary;
  static const Color bleSearching = warning;
  static const Color bleDisconnected = error;
}
