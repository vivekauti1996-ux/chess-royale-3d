import 'package:flutter/material.dart';

/// Royal palette from the product brief.
class AppColors {
  static const obsidian = Color(0xFF101116);
  static const midnight = Color(0xFF171C2B);
  static const royalGold = Color(0xFFD6AF62);
  static const champagne = Color(0xFFF2D99A);
  static const silver = Color(0xFFDCE1E8);
  static const emerald = Color(0xFF174D40);
  static const white = Color(0xFFFFFFFF);

  static const goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF2D99A), Color(0xFFD6AF62), Color(0xFF9C7A32)],
  );

  static const glassFill = Color(0x1AFFFFFF);
  static const glassBorder = Color(0x33FFFFFF);
}

Color withOpacityD(Color c, double o) => c.withAlpha((o.clamp(0.0, 1.0).toDouble() * 255).round());
