import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/royal_widgets.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..forward();
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer(const Duration(milliseconds: 1900), () {
      if (mounted) context.go('/home');
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RoyalBackground(
        child: Center(
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, __) {
              final v = Curves.easeOutCubic.transform(_c.value);
              return Opacity(
                opacity: v,
                child: Transform.scale(
                  scale: 0.85 + 0.15 * v,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const RadialGradient(colors: [Color(0xFF2B3558), Color(0xFF101116)]),
                          border: Border.all(color: AppColors.royalGold, width: 2.5),
                          boxShadow: [BoxShadow(color: AppColors.royalGold.withAlpha(120), blurRadius: 40)],
                        ),
                        child: const Icon(Icons.workspace_premium, size: 64, color: AppColors.champagne),
                      ),
                      const SizedBox(height: 26),
                      const GoldText('CHESS ROYALE', size: 32, letterSpacing: 5),
                      const SizedBox(height: 4),
                      const GoldText('3D', size: 22, letterSpacing: 14),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
