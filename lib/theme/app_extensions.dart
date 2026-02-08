import 'package:flutter/material.dart';

// Custom extensions for spacing and radius
extension AppSpacing on ThemeData {
  EdgeInsets get screenPadding => const EdgeInsets.all(16);
  EdgeInsets get cardPadding => const EdgeInsets.all(20);
  EdgeInsets get sectionPadding => const EdgeInsets.symmetric(
    horizontal: 16,
    vertical: 24,
  );
  double get borderRadiusSmall => 8;
  double get borderRadiusMedium => 12;
  double get borderRadiusLarge => 16;
  double get borderRadiusXLarge => 24;
}

// Custom text style helpers
extension AppTextStyles on TextTheme {
  TextStyle get trustBadge => const TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: Color(0xFF0A5C36),
    letterSpacing: 0.5,
  );

  TextStyle get priceHighlight => const TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: Color(0xFF0A5C36),
    letterSpacing: -0.25,
  );

  TextStyle get humanName => const TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: Color(0xFF2D3748),
    letterSpacing: 0,
  );

  TextStyle get transparentInfo => const TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: Color(0xFF4A5568),
    letterSpacing: 0.1,
  );
}