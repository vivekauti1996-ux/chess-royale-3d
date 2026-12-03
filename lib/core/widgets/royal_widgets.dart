import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../presentation/controllers/providers.dart';
import '../../presentation/widgets/board/board_themes.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

bool isDark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;
Color inkColor(BuildContext c) => isDark(c) ? Colors.white : const Color(0xFF1B1D26);

/// Full-screen themed background with soft glowing orbs.
class RoyalBackground extends ConsumerWidget {
  final Widget child;
  const RoyalBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final bg = kBackgrounds[s.background.clamp(0, kBackgrounds.length - 1).toInt()];
    final dark = isDark(context);
    final colors = dark ? bg.colors : [const Color(0xFFF7F1E3), const Color(0xFFEADFC6), const Color(0xFFF3ECD9)];
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors),
      ),
      child: Stack(
        children: [
          Positioned(top: -120, left: -80, child: _orb(bg.glow.withAlpha(dark ? 38 : 50), 340)),
          Positioned(bottom: -140, right: -100, child: _orb(bg.glow.withAlpha(dark ? 28 : 40), 380)),
          child,
        ],
      ),
    );
  }

  Widget _orb(Color c, double size) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [c, c.withAlpha(0)])),
        ),
      );
}

class GoldText extends StatelessWidget {
  final String text;
  final double size;
  final double letterSpacing;
  final FontWeight weight;
  final TextAlign? align;
  const GoldText(this.text, {super.key, this.size = 22, this.letterSpacing = 2, this.weight = FontWeight.w800, this.align});

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (r) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFF1C4), Color(0xFFF2D99A), Color(0xFFD6AF62), Color(0xFF9C7A32)],
        stops: [0, 0.35, 0.7, 1],
      ).createShader(r),
      child: Text(text,
          textAlign: align,
          style: TextStyle(fontFamily: AppTheme.serif, fontSize: size, fontWeight: weight, letterSpacing: letterSpacing, color: Colors.white)),
    );
  }
}

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final Color? tint;
  final bool blur; // backdrop blur is GPU-heavy: enable only on a few key surfaces
  const GlassCard({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.radius = 22, this.onTap, this.tint, this.blur = false});

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final panel = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? [(tint ?? Colors.white).withAlpha(34), (tint ?? Colors.white).withAlpha(10)]
              : [Colors.white.withAlpha(190), Colors.white.withAlpha(110)],
        ),
        border: Border.all(color: dark ? AppColors.glassBorder : AppColors.royalGold.withAlpha(120)),
      ),
      child: child,
    );
    final content = blur
        ? ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12), child: panel),
          )
        : panel;
    if (onTap == null) return content;
    return GestureDetector(onTap: onTap, behavior: HitTestBehavior.opaque, child: content);
  }
}

enum GlossStyle { gold, navy, emerald, danger }

/// Glossy button with metallic border, specular highlight and press animation.
class GlossyButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final GlossStyle style;
  final bool compact;
  final String? subtitle;
  const GlossyButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.style = GlossStyle.navy,
    this.compact = false,
    this.subtitle,
  });

  @override
  State<GlossyButton> createState() => _GlossyButtonState();
}

class _GlossyButtonState extends State<GlossyButton> with SingleTickerProviderStateMixin {
  bool _down = false;

  List<Color> get _fill {
    switch (widget.style) {
      case GlossStyle.gold:
        return const [Color(0xFFF7E3A8), Color(0xFFD6AF62), Color(0xFFA37F34)];
      case GlossStyle.emerald:
        return const [Color(0xFF2C8A72), Color(0xFF174D40), Color(0xFF0E3329)];
      case GlossStyle.danger:
        return const [Color(0xFFE05A5A), Color(0xFFA32A2A), Color(0xFF6E1717)];
      case GlossStyle.navy:
        return const [Color(0xFF2B3558), Color(0xFF171C2B), Color(0xFF0E1220)];
    }
  }

  @override
  Widget build(BuildContext context) {
    final gold = widget.style == GlossStyle.gold;
    final enabled = widget.onPressed != null;
    final fg = gold ? const Color(0xFF2B1D05) : Colors.white;
    final h = widget.compact ? 54.0 : 62.0;
    return AnimatedScale(
      scale: _down ? 0.97 : 1,
      duration: const Duration(milliseconds: 90),
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: GestureDetector(
          onTapDown: enabled ? (_) => setState(() => _down = true) : null,
          onTapCancel: () => setState(() => _down = false),
          onTapUp: enabled ? (_) => setState(() => _down = false) : null,
          onTap: widget.onPressed,
          child: Container(
            height: h,
            padding: const EdgeInsets.all(1.6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(h / 2.6),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFFFF1C4), Color(0xFFD6AF62), Color(0xFF7A5B1E), Color(0xFFF2D99A)],
              ),
              boxShadow: [
                BoxShadow(color: AppColors.royalGold.withAlpha(gold ? 90 : 40), blurRadius: 16, offset: const Offset(0, 5)),
                BoxShadow(color: Colors.black.withAlpha(110), blurRadius: 10, offset: const Offset(0, 4)),
              ],
            ),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(h / 2.6 - 1.6),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _fill),
              ),
              child: Stack(
                children: [
                  // specular highlight
                  Positioned(
                    left: 6,
                    right: 6,
                    top: 2,
                    height: h * 0.42,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(h / 3),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.white.withAlpha(gold ? 120 : 60), Colors.white.withAlpha(0)],
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.icon != null) ...[
                            Icon(widget.icon, color: gold ? const Color(0xFF3B2A0C) : AppColors.champagne, size: widget.compact ? 20 : 24),
                            const SizedBox(width: 10),
                          ],
                          Flexible(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(widget.label,
                                    maxLines: widget.compact ? 2 : 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        color: fg,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.1,
                                        fontSize: widget.compact ? 11.5 : 14.5, height: 1.15)),
                                if (widget.subtitle != null)
                                  Text(widget.subtitle!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: fg.withAlpha(170), fontSize: 11)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const List<List<Color>> kAvatarColors = [
  [Color(0xFFF2D99A), Color(0xFF9C7A32)],
  [Color(0xFF8EC5FF), Color(0xFF2B5FA8)],
  [Color(0xFF7FE0B8), Color(0xFF17705A)],
  [Color(0xFFFF9EB5), Color(0xFFA8325A)],
  [Color(0xFFC6A8FF), Color(0xFF5B38B5)],
  [Color(0xFFDCE1E8), Color(0xFF6C7384)],
];

const List<IconData> kAvatarIcons = [
  Icons.workspace_premium,
  Icons.shield,
  Icons.local_fire_department,
  Icons.diamond,
  Icons.bolt,
  Icons.psychology,
];

class AvatarBadge extends StatelessWidget {
  final int index;
  final double size;
  final String? name;
  final bool ai;
  final bool thinking;
  const AvatarBadge({super.key, this.index = 0, this.size = 46, this.name, this.ai = false, this.thinking = false});

  @override
  Widget build(BuildContext context) {
    final c = kAvatarColors[index % kAvatarColors.length];
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(colors: [Color(0xFFFFF1C4), Color(0xFF9C7A32)]),
        boxShadow: [
          if (thinking) BoxShadow(color: AppColors.champagne.withAlpha(180), blurRadius: 14, spreadRadius: 2),
        ],
      ),
      child: Container(
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c)),
        child: Icon(ai ? Icons.smart_toy : kAvatarIcons[index % kAvatarIcons.length], color: Colors.white, size: size * 0.5),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
        child: Row(
          children: [
            Container(width: 4, height: 18, decoration: BoxDecoration(gradient: AppColors.goldGradient, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text.toUpperCase(),
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.6,
                      fontSize: 13,
                      color: isDark(context) ? AppColors.champagne : const Color(0xFF6B4E14))),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  const StatTile({super.key, required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) => GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        radius: 18,
        child: Row(
          children: [
            Icon(icon, color: AppColors.royalGold, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  Text(label, style: TextStyle(fontSize: 11, color: inkColor(context).withAlpha(160))),
                ],
              ),
            ),
          ],
        ),
      );
}

/// Animated counter used by the statistics dashboard.
class CountUp extends StatelessWidget {
  final double value;
  final String suffix;
  final int decimals;
  final TextStyle? style;
  const CountUp(this.value, {super.key, this.suffix = '', this.decimals = 0, this.style});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => Text('${v.toStringAsFixed(decimals)}$suffix', style: style),
      );
}

/// Screen-space falling gold particles for victory celebrations.
class GoldRain extends StatefulWidget {
  final bool active;
  const GoldRain({super.key, this.active = true});

  @override
  State<GoldRain> createState() => _GoldRainState();
}

class _GoldRainState extends State<GoldRain> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();
  final math.Random _r = math.Random(5);
  late final List<List<double>> _p = List.generate(70, (i) => [_r.nextDouble(), _r.nextDouble(), 0.4 + _r.nextDouble() * 0.9, 2 + _r.nextDouble() * 4, _r.nextDouble() * 6.28]);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return const SizedBox.shrink();
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(painter: _RainPainter(_p, _c.value), size: Size.infinite),
      ),
    );
  }
}

class _RainPainter extends CustomPainter {
  final List<List<double>> p;
  final double t;
  _RainPainter(this.p, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final q in p) {
      final y = ((q[1] + t * q[2]) % 1.0) * (size.height + 40) - 20;
      final x = q[0] * size.width + math.sin(t * 6.28 * 2 + q[4]) * 14;
      paint.color = Color.lerp(const Color(0xFFF2D99A), const Color(0xFFD6AF62), (math.sin(q[4] + t * 12) + 1) / 2)!.withAlpha(220);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * 6.28 * 2 + q[4]);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: q[3] * 1.6, height: q[3]), const Radius.circular(1.5)), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _RainPainter old) => true;
}

void showToast(BuildContext context, String msg) {
  final m = ScaffoldMessenger.maybeOf(context);
  m?.hideCurrentSnackBar();
  m?.showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 3)));
}
