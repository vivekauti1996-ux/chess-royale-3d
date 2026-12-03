import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/royal_widgets.dart';
import '../../data/models/models.dart';
import '../../data/repositories/repositories.dart';
import '../../data/static/achievements.dart';
import '../controllers/providers.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final statsAsync = ref.watch(statsProvider);
    final unlocked = (ref.watch(achievementsProvider).valueOrNull ?? []).map((e) => e.id).toSet();
    final stats = statsAsync.valueOrNull ?? PlayerStats(rating: profile.rating, bestRating: profile.bestRating);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('PLAYER PROFILE')),
      body: RoyalBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 60, 16, 28),
            children: [
              GlassCard(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  Row(children: [
                    AvatarBadge(index: profile.avatar, size: 72),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Flexible(child: Text(profile.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900), overflow: TextOverflow.ellipsis)),
                          IconButton(
                            icon: const Icon(Icons.edit, size: 18, color: AppColors.champagne),
                            onPressed: () => _editName(context, ref, profile),
                          ),
                        ]),
                        Text('Level ${profile.level}  ·  ${profile.xp} XP', style: TextStyle(color: inkColor(context).withAlpha(190))),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: profile.levelProgress),
                            duration: const Duration(milliseconds: 900),
                            curve: Curves.easeOutCubic,
                            builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 8, color: AppColors.royalGold, backgroundColor: AppColors.royalGold.withAlpha(40)),
                          ),
                        ),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  Wrap(spacing: 10, runSpacing: 10, children: [
                    for (var i = 0; i < kAvatarColors.length; i++)
                      GestureDetector(
                        onTap: () => ref.read(profileProvider.notifier).set(profile.copyWith(avatar: i)),
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: profile.avatar == i ? AppColors.champagne : Colors.transparent, width: 2)),
                          child: AvatarBadge(index: i, size: 38),
                        ),
                      ),
                  ]),
                ]),
              ),
              const SectionTitle('Statistics'),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: 2.5,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                children: [
                  _anim(context, 'Rating', stats.rating.toDouble(), Icons.trending_up),
                  _anim(context, 'Best rating', stats.bestRating.toDouble(), Icons.military_tech),
                  _anim(context, 'Games played', stats.played.toDouble(), Icons.sports_esports),
                  _anim(context, 'Win rate', stats.winPct, Icons.percent, suffix: '%', decimals: 1),
                  _anim(context, 'Wins', stats.wins.toDouble(), Icons.emoji_events),
                  _anim(context, 'Losses', stats.losses.toDouble(), Icons.heart_broken),
                  _anim(context, 'Draws', stats.draws.toDouble(), Icons.handshake),
                  _anim(context, 'Win streak', stats.currentStreak.toDouble(), Icons.local_fire_department),
                ],
              ),
              const SizedBox(height: 10),
              StatTile(label: 'Average game duration', value: stats.played == 0 ? '—' : formatDuration(stats.avgDurationSec.round()), icon: Icons.timer),
              const SectionTitle('Performance'),
              GlassCard(
                padding: const EdgeInsets.fromLTRB(10, 14, 14, 10),
                child: SizedBox(height: 170, child: RatingChart(points: stats.ratingHistory.map((e) => e.rating).toList())),
              ),
              const SectionTitle('Favorite openings'),
              GlassCard(
                child: stats.favoriteOpenings.isEmpty
                    ? Text('Play some games to see your favourite openings.', style: TextStyle(color: inkColor(context).withAlpha(170)))
                    : Column(children: [
                        for (final e in stats.favoriteOpenings)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(children: [
                              Expanded(flex: 4, child: Text(e.key, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
                              Expanded(
                                flex: 5,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(5),
                                  child: TweenAnimationBuilder<double>(
                                    tween: Tween(begin: 0, end: e.value / stats.favoriteOpenings.first.value),
                                    duration: const Duration(milliseconds: 800),
                                    builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 10, color: AppColors.royalGold, backgroundColor: AppColors.royalGold.withAlpha(30)),
                                  ),
                                ),
                              ),
                              SizedBox(width: 30, child: Text('${e.value}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w800))),
                            ]),
                          ),
                      ]),
              ),
              SectionTitle('Achievements', trailing: Text('${unlocked.length} / ${kAchievements.length}', style: const TextStyle(fontWeight: FontWeight.w700))),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.88,
                children: [
                  for (final a in kAchievements) _achievement(context, a, unlocked.contains(a.id)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _anim(BuildContext context, String label, double v, IconData icon, {String suffix = '', int decimals = 0}) {
    return GlassCard(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(children: [
        Icon(icon, color: AppColors.royalGold, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            CountUp(v, suffix: suffix, decimals: decimals, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
            Text(label, style: TextStyle(fontSize: 11, color: inkColor(context).withAlpha(160))),
          ]),
        ),
      ]),
    );
  }

  Widget _achievement(BuildContext context, AchievementDef a, bool got) {
    return GlassCard(
      radius: 18,
      padding: const EdgeInsets.all(8),
      tint: got ? AppColors.royalGold : null,
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(_achIcon(a.icon), size: 30, color: got ? AppColors.champagne : inkColor(context).withAlpha(60)),
        const SizedBox(height: 6),
        Text(a.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: got ? null : inkColor(context).withAlpha(110))),
        Text(a.description, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 9, color: inkColor(context).withAlpha(got ? 170 : 80))),
      ]),
    );
  }

  IconData _achIcon(String n) {
    switch (n) {
      case 'emoji_events':
        return Icons.emoji_events;
      case 'sports_esports':
        return Icons.sports_esports;
      case 'local_fire_department':
        return Icons.local_fire_department;
      case 'bolt':
        return Icons.bolt;
      case 'shield':
        return Icons.shield;
      case 'diamond':
        return Icons.diamond;
      case 'flash_on':
        return Icons.flash_on;
      case 'directions_run':
        return Icons.directions_run;
      case 'workspace_premium':
        return Icons.workspace_premium;
      case 'castle':
        return Icons.castle;
      case 'extension':
        return Icons.extension;
      case 'today':
        return Icons.today;
      case 'trending_up':
        return Icons.trending_up;
      case 'military_tech':
        return Icons.military_tech;
      default:
        return Icons.school;
    }
  }

  Future<void> _editName(BuildContext context, WidgetRef ref, UserProfile p) async {
    final c = TextEditingController(text: p.name);
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Display name'),
        content: TextField(controller: c, maxLength: 18, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (res != null && res.isNotEmpty) {
      await ref.read(profileProvider.notifier).set(p.copyWith(name: res));
    }
  }
}

/// Animated line chart of rating history.
class RatingChart extends StatefulWidget {
  final List<int> points;
  const RatingChart({super.key, required this.points});

  @override
  State<RatingChart> createState() => _RatingChartState();
}

class _RatingChartState extends State<RatingChart> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.points.length < 2) {
      return Center(child: Text('Your rating curve appears after your first rated game.', textAlign: TextAlign.center, style: TextStyle(color: inkColor(context).withAlpha(170))));
    }
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => CustomPaint(painter: _ChartPainter(widget.points, Curves.easeOutCubic.transform(_c.value), inkColor(context)), size: Size.infinite),
    );
  }
}

class _ChartPainter extends CustomPainter {
  final List<int> pts;
  final double t;
  final Color ink;
  _ChartPainter(this.pts, this.t, this.ink);

  @override
  void paint(Canvas canvas, Size size) {
    final data = pts.length > 40 ? pts.sublist(pts.length - 40) : pts;
    final mn = data.reduce(math.min) - 30;
    final mx = data.reduce(math.max) + 30;
    final w = size.width - 36, h = size.height - 18;
    Offset p(int i) => Offset(36 + w * i / (data.length - 1), 6 + h * (1 - (data[i] - mn) / (mx - mn)));
    final grid = Paint()
      ..color = ink.withAlpha(30)
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = 6 + h * i / 3;
      canvas.drawLine(Offset(36, y), Offset(size.width, y), grid);
      final v = (mx - (mx - mn) * i / 3).round();
      final tp = TextPainter(text: TextSpan(text: '$v', style: TextStyle(fontSize: 9, color: ink.withAlpha(150))), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }
    final path = Path()..moveTo(p(0).dx, p(0).dy);
    for (var i = 1; i < data.length; i++) {
      final a = p(i - 1), b = p(i);
      final cx = (a.dx + b.dx) / 2;
      path.cubicTo(cx, a.dy, cx, b.dy, b.dx, b.dy);
    }
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, 36 + w * t, size.height));
    final fill = Path.from(path)
      ..lineTo(p(data.length - 1).dx, 6 + h)
      ..lineTo(p(0).dx, 6 + h)
      ..close();
    canvas.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [AppColors.royalGold.withAlpha(110), AppColors.royalGold.withAlpha(0)]).createShader(Rect.fromLTWH(0, 0, size.width, size.height)));
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = AppColors.champagne);
    canvas.restore();
    final last = p(data.length - 1);
    if (t > 0.98) canvas.drawCircle(last, 5, Paint()..color = AppColors.champagne);
  }

  @override
  bool shouldRepaint(covariant _ChartPainter old) => old.t != t || old.pts != pts;
}
