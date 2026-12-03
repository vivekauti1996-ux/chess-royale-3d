import 'package:flutter/material.dart';

import 'app_colors.dart';

class AppTheme {
  static const String serif = 'serif';

  static ThemeData dark() => _build(Brightness.dark);
  static ThemeData light() => _build(Brightness.light);

  static ThemeData _build(Brightness b) {
    final dark = b == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.royalGold,
      brightness: b,
      primary: AppColors.royalGold,
      secondary: AppColors.emerald,
      surface: dark ? AppColors.midnight : const Color(0xFFFBF7EE),
    );
    final text = (dark ? ThemeData.dark() : ThemeData.light()).textTheme.apply(
          bodyColor: dark ? AppColors.white : const Color(0xFF1B1D26),
          displayColor: dark ? AppColors.white : const Color(0xFF1B1D26),
        );
    return ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: scheme,
      scaffoldBackgroundColor: dark ? AppColors.obsidian : const Color(0xFFF1EBDD),
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: serif,
          fontSize: 20,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w700,
          color: dark ? AppColors.champagne : const Color(0xFF3B2A0C),
        ),
        iconTheme: IconThemeData(color: dark ? AppColors.champagne : const Color(0xFF3B2A0C)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? AppColors.midnight : const Color(0xFF2A2C38),
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: AppColors.royalGold,
        thumbColor: AppColors.champagne,
        inactiveTrackColor: AppColors.royalGold.withAlpha(60),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.champagne : Colors.grey),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.royalGold.withAlpha(150) : Colors.grey.withAlpha(80)),
      ),
    );
  }
}
