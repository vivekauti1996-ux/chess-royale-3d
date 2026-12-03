import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../ai/ai_service.dart';
import '../../chess_engine/position.dart';
import '../../core/services/audio_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/royal_widgets.dart';
import '../../data/models/models.dart';
import '../../data/static/puzzle_data.dart';
import '../controllers/game_config.dart';
import '../controllers/providers.dart';
import '../widgets/board/board_view.dart';
import 'puzzle_screen.dart';

String newSessionId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);

Puzzle dailyPuzzle() {
  final n = DateTime.now();
  final day = n.difference(DateTime(n.year, 1, 1)).inDays + n.year * 7;
  return kPuzzles[day % kPuzzles.length];
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final board = Position.start().b;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncPending());
  }

  /// Uploads finished offline games when the user is signed in and online.
  Future<void> _syncPending() async {
    final online = ref.read(onlineServiceProvider);
    if (!online.available || !online.isSignedIn) return;
    try {
      final db = ref.read(databaseProvider);
      for (final g in await db.unsyncedGames()) {
        await online.backupGame(g.id, {
          'mode': g.mode.name,
          'white': g.whiteName,
          'black': g.blackName,
          'result': g.result,
          'pgn': g.pgn,
          'startedAt': g.startedAt,
        });
        await db.markSynced(g.id);
      }
    } catch (_) {}
  }

  void _click() => ref.read(audioProvider).sfx(Sfx.click, ref.read(settingsProvider));

  void _quickPlay() {
    _click();
    final p = ref.read(profileProvider);
    context.push(
        '/game',
        extra: GameConfig(
          id: newSessionId(),
          mode: GameMode.ai,
          userColor: 0,
          level: AiLevel.medium,
          whiteName: p.name,
          blackName: 'Royale AI',
          whiteRating: p.rating,
          blackRating: AiLevel.medium.approxElo,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider);
    final settings = ref.watch(settingsProvider);
    final active = ref.watch(activeGameProvider).valueOrNull;
    final daily = dailyPuzzle();
    final solved = ref.watch(puzzleProgressProvider).valueOrNull ?? {};

    return Scaffold(
      body: RoyalBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              _topBar(profile),
              const SizedBox(height: 6),
              SizedBox(
                height: MediaQuery.of(context).size.width * 1.0,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: BoardView(
                        board: board,
                        settings: settings,
                        interactive: false,
                        showcase: true,
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: GlassCard(
                        radius: 18,
                        blur: true,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        onTap: () => context.push('/puzzle', extra: PuzzleArgs(daily, daily: true)),
                        child: Row(
                          children: [
                            const Icon(Icons.today, color: AppColors.royalGold),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('DAILY CHALLENGE', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.3, fontSize: 12)),
                                  Text('${daily.title} · ${puzzleThemeLabel(daily.theme)}', style: TextStyle(fontSize: 12, color: inkColor(context).withAlpha(190))),
                                ],
                              ),
                            ),
                            Icon(solved[daily.id] == true ? Icons.check_circle : Icons.chevron_right, color: solved[daily.id] == true ? const Color(0xFF4CD6A0) : AppColors.champagne),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (active != null) _resumeCard(active),
              GlossyButton(label: 'PLAY NOW', subtitle: 'Quick game vs the engine', icon: Icons.play_arrow_rounded, style: GlossStyle.gold, onPressed: _quickPlay),
              const SizedBox(height: 12),
              _grid([
                _Item('PLAY AGAINST AI', Icons.smart_toy, () => context.push('/setup/ai')),
                _Item('TWO PLAYER OFFLINE', Icons.people_alt, () => context.push('/setup/local')),
                _Item('ONLINE MULTIPLAYER', Icons.public, () => context.push('/online')),
                _Item('DAILY CHALLENGE', Icons.today, () => context.push('/puzzle', extra: PuzzleArgs(daily, daily: true))),
                _Item('CHESS PUZZLES', Icons.extension, () => context.push('/puzzles')),
                _Item('LEARN CHESS', Icons.school, () => context.push('/learn')),
                _Item('GAME HISTORY', Icons.history, () => context.push('/history')),
                _Item('PROFILE & STATS', Icons.insights, () => context.push('/profile')),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar(UserProfile p) {
    return Row(
      children: [
        GestureDetector(
          onTap: () => context.push('/profile'),
          child: Row(
            children: [
              AvatarBadge(index: p.avatar, size: 48),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 2),
                  Row(children: [
                    _chip(Icons.military_tech, 'Lv ${p.level}'),
                    const SizedBox(width: 6),
                    _chip(Icons.trending_up, '${p.rating}'),
                  ]),
                ],
              ),
            ],
          ),
        ),
        const Spacer(),
        const Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            GoldText('CHESS ROYALE', size: 17, letterSpacing: 2.5),
            GoldText('3D', size: 13, letterSpacing: 8),
          ],
        ),
        const SizedBox(width: 6),
        IconButton(
          onPressed: () => context.push('/settings'),
          icon: const Icon(Icons.settings, color: AppColors.royalGold),
          tooltip: 'Settings',
        ),
      ],
    );
  }

  Widget _chip(IconData i, String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: AppColors.royalGold.withAlpha(40),
          border: Border.all(color: AppColors.royalGold.withAlpha(120)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(i, size: 12, color: AppColors.royalGold),
          const SizedBox(width: 3),
          Text(t, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        ]),
      );

  Widget _resumeCard(String json) {
    GameConfig? cfg;
    try {
      cfg = GameConfig.fromJson(jsonDecode(json) as Map<String, dynamic>);
    } catch (_) {}
    if (cfg == null) return const SizedBox.shrink();
    final c = cfg;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlossyButton(
        label: 'RESUME GAME',
        subtitle: '${c.mode == GameMode.ai ? 'vs ${c.level.label} AI' : 'Two players'} · ${c.initialMoves.length} moves played',
        icon: Icons.restore,
        style: GlossStyle.emerald,
        onPressed: () {
          _click();
          context.push('/game', extra: c);
        },
      ),
    );
  }

  Widget _grid(List<_Item> items) {
    return LayoutBuilder(builder: (context, c) {
      final w = (c.maxWidth - 12) / 2;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final it in items)
            SizedBox(
              width: w,
              child: GlossyButton(
                label: it.label,
                icon: it.icon,
                compact: true,
                onPressed: () {
                  _click();
                  it.onTap();
                },
              ),
            ),
        ],
      );
    });
  }
}

class _Item {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  _Item(this.label, this.icon, this.onTap);
}
