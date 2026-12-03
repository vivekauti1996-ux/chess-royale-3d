import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../chess_engine/types.dart';
import '../../core/services/audio_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/royal_widgets.dart';
import '../../data/models/models.dart';
import '../../data/static/puzzle_data.dart';
import '../controllers/board_session.dart';
import '../controllers/providers.dart';
import '../widgets/board/board_view.dart';

class PuzzleArgs {
  final Puzzle puzzle;
  final bool daily;
  const PuzzleArgs(this.puzzle, {this.daily = false});
}

class PuzzleListScreen extends ConsumerWidget {
  const PuzzleListScreen({super.key});

  IconData _icon(PuzzleTheme t) {
    switch (t) {
      case PuzzleTheme.mateIn1:
        return Icons.looks_one;
      case PuzzleTheme.mateIn2:
        return Icons.looks_two;
      case PuzzleTheme.fork:
        return Icons.call_split;
      case PuzzleTheme.pin:
        return Icons.push_pin;
      case PuzzleTheme.skewer:
        return Icons.swap_vert;
      case PuzzleTheme.discovered:
        return Icons.visibility;
      case PuzzleTheme.endgame:
        return Icons.flag;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final solved = ref.watch(puzzleProgressProvider).valueOrNull ?? {};
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('CHESS PUZZLES')),
      body: RoyalBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 60, 16, 24),
            children: [
              for (final t in PuzzleTheme.values) ...[
                () {
                  final list = kPuzzles.where((p) => p.theme == t).toList();
                  final done = list.where((p) => solved[p.id] == true).length;
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SectionTitle(puzzleThemeLabel(t), trailing: Text('$done / ${list.length}', style: const TextStyle(fontWeight: FontWeight.w700))),
                    for (final p in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: GlassCard(
                          radius: 16,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          onTap: () => context.push('/puzzle', extra: PuzzleArgs(p)),
                          child: Row(children: [
                            Icon(_icon(t), color: AppColors.royalGold),
                            const SizedBox(width: 12),
                            Expanded(child: Text(p.title, style: const TextStyle(fontWeight: FontWeight.w700))),
                            Text('${p.rating}', style: TextStyle(color: inkColor(context).withAlpha(150), fontSize: 12)),
                            const SizedBox(width: 8),
                            Icon(solved[p.id] == true ? Icons.check_circle : Icons.chevron_right, color: solved[p.id] == true ? const Color(0xFF4CD6A0) : AppColors.champagne),
                          ]),
                        ),
                      ),
                  ]);
                }(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class PuzzleScreen extends ConsumerStatefulWidget {
  final PuzzleArgs args;
  const PuzzleScreen({super.key, required this.args});

  @override
  ConsumerState<PuzzleScreen> createState() => _PuzzleScreenState();
}

class _PuzzleScreenState extends ConsumerState<PuzzleScreen> {
  late Puzzle puzzle = widget.args.puzzle;
  late BoardSession s;
  int solverIdx = 0;
  bool busy = false;
  bool solved = false;
  int mistakes = 0;
  int hintLevel = 0;
  String message = '';
  bool messageBad = false;
  List<List<int>> arrows = [];
  List<int> highlights = [];
  late int solver;

  @override
  void initState() {
    super.initState();
    _load(puzzle);
  }

  void _load(Puzzle p) {
    puzzle = p;
    s = BoardSession(p.fen);
    solver = s.game.turn;
    solverIdx = 0;
    solved = false;
    mistakes = 0;
    hintLevel = 0;
    busy = false;
    arrows = [];
    highlights = [];
    message = '${solver == WHITE ? 'White' : 'Black'} to move — ${puzzleThemeLabel(p.theme).toLowerCase()}';
    messageBad = false;
  }

  void _sfx(Sfx x) => ref.read(audioProvider).sfx(x, ref.read(settingsProvider));

  bool _acceptable(int m) {
    final uci = s.game.pos.uci(m);
    final i = solverIdx * 2;
    if (i < puzzle.solution.length && uci == puzzle.solution[i]) return true;
    if (solverIdx == 0 && puzzle.alts.contains(uci)) return true;
    if (s.deliversMate(m)) return true;
    // Later tactical moves: any capture of a knight or better is fine.
    if (i < puzzle.solution.length && solverIdx > 0) {
      final expected = puzzle.solution[i];
      final em = s.game.pos.moveFromUci(expected);
      if (em != null && (moveFlags(em) & FLAG_CAPTURE) != 0 && (moveFlags(m) & FLAG_CAPTURE) != 0) {
        final victim = pieceType(s.game.board[moveTo(m)]);
        if (victim >= KNIGHT) return true;
      }
    }
    return false;
  }

  void _onTap(int sq) {
    if (busy || solved) return;
    final moves = s.tap(sq);
    if (moves == null) {
      setState(() {});
      return;
    }
    final m = moves.firstWhere((x) => movePromo(x) == QUEEN, orElse: () => moves.first);
    if (!_acceptable(m)) {
      mistakes++;
      s.clearSelection();
      _sfx(Sfx.illegal);
      setState(() {
        message = 'Not quite — try again.';
        messageBad = true;
      });
      return;
    }
    s.play(m);
    messageBad = false;
    arrows = [];
    highlights = [];
    _sfx(s.game.termination == Termination.checkmate ? Sfx.checkmate : (s.game.isCheck ? Sfx.check : Sfx.move));
    final replyIdx = solverIdx * 2 + 1;
    if (s.game.isOver || replyIdx >= puzzle.solution.length) {
      _solved();
      return;
    }
    busy = true;
    message = 'Good move!';
    setState(() {});
    Timer(const Duration(milliseconds: 750), () {
      if (!mounted) return;
      var reply = s.game.pos.moveFromUci(puzzle.solution[replyIdx]);
      reply ??= s.game.legalMoves().isEmpty ? null : s.game.legalMoves().first;
      if (reply != null) {
        s.play(reply);
        _sfx(s.game.isCheck ? Sfx.check : Sfx.move);
      }
      solverIdx++;
      busy = false;
      if (solverIdx * 2 >= puzzle.solution.length || s.game.isOver) {
        _solved();
      } else {
        message = 'Your move.';
        setState(() {});
      }
    });
  }

  Future<void> _solved() async {
    solved = true;
    busy = false;
    message = mistakes == 0 ? 'Brilliant! Puzzle solved.' : 'Solved after $mistakes mistake${mistakes == 1 ? '' : 's'}.';
    _sfx(Sfx.victory);
    setState(() {});
    final repo = ref.read(puzzleRepoProvider);
    await repo.record(puzzle.id, solved: true);
    if (widget.args.daily) await repo.markDailyDone();
    final stats = await ref.read(gameRepoProvider).stats(ref.read(profileProvider));
    final solvedCount = (await repo.solved()).values.where((v) => v).length;
    final fresh = await ref.read(achievementRepoProvider).evaluate(stats: stats, puzzlesSolved: solvedCount, dailySolved: await repo.dailySolvedCount());
    final p = ref.read(profileProvider);
    await ref.read(profileProvider.notifier).set(p.copyWith(xp: p.xp + 6 + (mistakes == 0 ? 4 : 0)));
    ref.read(dataVersionProvider.notifier).state++;
    if (mounted && fresh.isNotEmpty) showToast(context, 'Achievement unlocked: ${fresh.first.title}');
  }

  void _hint() {
    if (solved || busy) return;
    final i = solverIdx * 2;
    if (i >= puzzle.solution.length) return;
    final mv = s.game.pos.moveFromUci(puzzle.solution[i]);
    if (mv == null) return;
    setState(() {
      hintLevel++;
      if (hintLevel == 1) {
        message = 'Hint: ${puzzle.hint}';
        highlights = [moveFrom(mv)];
      } else {
        arrows = [[moveFrom(mv), moveTo(mv)]];
        message = 'Move the highlighted piece along the arrow.';
      }
      messageBad = false;
    });
  }

  void _next() {
    final idx = kPuzzles.indexWhere((p) => p.id == puzzle.id);
    final next = kPuzzles[(idx + 1) % kPuzzles.length];
    setState(() => _load(next));
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    return Scaffold(
      body: RoyalBackground(
        child: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 12, 0),
                    child: Row(children: [
                      IconButton(onPressed: () => context.pop(), icon: const Icon(Icons.arrow_back, color: AppColors.champagne)),
                      Expanded(child: Text(widget.args.daily ? 'DAILY CHALLENGE' : 'PUZZLE', style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 2, color: AppColors.champagne))),
                      Text('★ ${puzzle.rating}', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.royalGold)),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: GlassCard(
                      radius: 16,
                      padding: const EdgeInsets.all(12),
                      child: Row(children: [
                        Icon(solved ? Icons.check_circle : (messageBad ? Icons.error_outline : Icons.extension), color: solved ? const Color(0xFF4CD6A0) : (messageBad ? const Color(0xFFFF7A7A) : AppColors.royalGold)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(puzzle.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                            Text(message, style: TextStyle(fontSize: 12, color: inkColor(context).withAlpha(200))),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                  Expanded(
                    child: BoardView(
                      board: s.board,
                      settings: settings,
                      flipped: solver == BLACK,
                      selected: s.selected,
                      targets: s.targets,
                      lastFrom: s.lastFrom,
                      lastTo: s.lastTo,
                      checkSquare: s.checkSquare,
                      mateSquare: s.mateSquare,
                      event: s.event,
                      arrows: arrows,
                      highlights: highlights,
                      onSquareTap: _onTap,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: Row(children: [
                      Expanded(child: GlossyButton(label: 'HINT', icon: Icons.lightbulb_outline, compact: true, onPressed: solved ? null : _hint)),
                      const SizedBox(width: 10),
                      Expanded(child: GlossyButton(label: 'RESET', icon: Icons.refresh, compact: true, onPressed: () => setState(() => _load(puzzle)))),
                      const SizedBox(width: 10),
                      Expanded(child: GlossyButton(label: 'NEXT', icon: Icons.skip_next, compact: true, style: solved ? GlossStyle.gold : GlossStyle.navy, onPressed: _next)),
                    ]),
                  ),
                ],
              ),
              if (solved) const Positioned.fill(child: GoldRain()),
            ],
          ),
        ),
      ),
    );
  }
}
