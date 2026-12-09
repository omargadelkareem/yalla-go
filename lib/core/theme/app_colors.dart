import 'package:flutter/material.dart';

abstract final class AppColors {
  // Yalla Go brand identity — Burgundy + White (legacy aliases retained).
  static const Color navy = Color(0xFF800020);
  static const Color navyDeep = Color(0xFF600018);
  static const Color turquoise = Color(0xFF800020);
  static const Color turquoiseDark = Color(0xFF600018);
  static const Color white = Color(0xFFFFFFFF);
  static const Color background = Color(0xFFFFFFFF);
  static const Color surfaceSoft = Color(0xFFF8F1F3);
  static const Color textDark = Color(0xFF252125);
  static const Color textMutedDark = Color(0xFF70666A);

  // Compatibility aliases while the remaining screens are migrated.
  static const Color charcoal = navy;
  static const Color surface = navyDeep;
  static const Color ivory = white;
  static const Color ivorySoft = background;
  static const Color bronze = turquoise;
  static const Color bronzeLight = turquoiseDark;
  static const Color textPrimary = white;
  static const Color textMuted = Color(0xFFE8CDD4);
}
