import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../chess_engine/types.dart';
import '../../core/services/audio_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/royal_widgets.dart';
import '../../data/models/lesson.dart';
import '../../data/static/lesson_data.dart';
import '../controllers/board_session.dart';
import '../controllers/providers.dart';
import '../widgets/board/board_view.dart';

IconData _lessonIcon(String n) {
  switch (n) {
    case 'school':
      return Icons.school;
    case 'extension':
      return Icons.extension;
    case 'flag':
      return Icons.flag;
    case 'center_focus_strong':
      return Icons.center_focus_strong;
    case 'bolt':
      return Icons.bolt;
    case 'psychology':
      return Icons.psychology;
    case 'emoji_events':
      return Icons.emoji_events;
    default:
      return Icons.auto_stories;
  }
}

final lessonsDoneProvider = FutureProvider.autoDispose<Set<String>>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.read(puzzleRepoProvider).lessonsDone();
});

class LearnScreen extends ConsumerWidget {
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = ref.watch(lessonsDoneProvider).valueOrNull ?? {};
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('CHESS ACADEMY')),
      body: RoyalBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 64, 16, 24),
            children: [
              Text('Interactive lessons with a board you can play on. Every move is explained.',
                  style: TextStyle(color: inkColor(context).withAlpha(190))),
              const SizedBox(height: 14),
              for (var i = 0; i < kLessons.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    onTap: () => context.push('/lesson/${kLessons[i].id}'),
                    child: Row(children: [
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(shape: BoxShape.circle, gradient: AppColors.goldGradient),
                        child: Icon(_lessonIcon(kLessons[i].icon), color: const Color(0xFF2B1D05)),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${i + 1}. ${kLessons[i].title}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                          Text(kLessons[i].subtitle, style: TextStyle(fontSize: 12, color: inkColor(context).withAlpha(170))),
                          Text('${kLessons[i].steps.length} steps', style: const TextStyle(fontSize: 11, color: AppColors.royalGold)),
                        ]),
                      ),
                      Icon(done.contains(kLessons[i].id) ? Icons.check_circle : Icons.chevron_right,
                          color: done.contains(kLessons[i].id) ? const Color(0xFF4CD6A0) : AppColors.champagne),
                    ]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class LessonScreen extends ConsumerStatefulWidget {
  final String lessonId;
  const LessonScreen({super.key, required this.lessonId});

  @override
  ConsumerState<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends ConsumerState<LessonScreen> {
  late final Lesson lesson = kLessons.firstWhere((l) => l.id == widget.lessonId, orElse: () => kLessons.first);
  int step = 0;
  late BoardSession s;
  bool demoRunning = false;
  bool taskDone = false;
  String feedback = '';
  bool feedbackBad = false;
  int _runToken = 0;

  LessonStep get cur => lesson.steps[step];

  @override
  void initState() {
    super.initState();
    _loadStep(0);
  }

  @override
  void dispose() {
    _runToken++;
    super.dispose();
  }

  void _loadStep(int i) {
    _runToken++;
    step = i;
    s = BoardSession(cur.fen);
    demoRunning = false;
    taskDone = !cur.isTask;
    feedback = cur.isTask ? 'Your turn: ${cur.task.isEmpty ? 'make any legal move' : 'find the right move'}.' : '';
    feedbackBad = false;
  }

  void _sfx(Sfx x) => ref.read(audioProvider).sfx(x, ref.read(settingsProvider));

  Future<void> _showMe() async {
    if (demoRunning || cur.demo.isEmpty) return;
    final token = ++_runToken;
    setState(() {
      s.reset(cur.fen);
      demoRunning = true;
      feedback = 'Watch carefully…';
      feedbackBad = false;
    });
    for (final u in cur.demo) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (!mounted || token != _runToken) return;
      final rec = s.playUci(u);
      if (rec != null) _sfx(s.game.isCheck ? Sfx.check : Sfx.move);
      setState(() {});
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted || token != _runToken) return;
    setState(() {
      demoRunning = false;
      feedback = s.game.isOver ? 'Final position: ${terminationText()}.' : 'That is the idea. Press "Show me" to watch again.';
    });
  }

  String terminationText() => s.game.termination == Termination.checkmate ? 'checkmate' : (s.game.termination == Termination.stalemate ? 'stalemate — a draw' : 'game over');

  void _onTap(int sq) {
    if (demoRunning || !cur.isTask || taskDone) return;
    final moves = s.tap(sq);
    if (moves == null) {
      setState(() {});
      return;
    }
    final m = moves.firstWhere((x) => movePromo(x) == QUEEN, orElse: () => moves.first);
    final uci = s.game.pos.uci(m);
    final ok = cur.task.isEmpty || cur.task.contains(uci);
    if (!ok) {
      s.clearSelection();
      _sfx(Sfx.illegal);
      setState(() {
        feedback = 'Not that one — look at the highlighted squares and try again.';
        feedbackBad = true;
      });
      return;
    }
    s.play(m);
    _sfx(s.game.isCheck ? Sfx.check : Sfx.move);
    setState(() {
      taskDone = true;
      feedbackBad = false;
      feedback = s.game.isOver ? 'Excellent — ${terminationText()}!' : 'Well done!';
    });
  }

  Future<void> _next() async {
    if (step < lesson.steps.length - 1) {
      setState(() => _loadStep(step + 1));
    } else {
      final repo = ref.read(puzzleRepoProvider);
      await repo.markLessonDone(lesson.id);
      final stats = await ref.read(gameRepoProvider).stats(ref.read(profileProvider));
      final solved = (await repo.solved()).values.where((v) => v).length;
      await ref.read(achievementRepoProvider).evaluate(stats: stats, puzzlesSolved: solved, lessonCompleted: true);
      final p = ref.read(profileProvider);
      await ref.read(profileProvider.notifier).set(p.copyWith(xp: p.xp + 12));
      ref.read(dataVersionProvider.notifier).state++;
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Lesson complete!'),
          content: Text('You finished "${lesson.title}". +12 XP'),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Great'))],
        ),
      );
      if (mounted) context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final hl = cur.highlights.map(_sq).toList();
    final arrows = <List<int>>[
      for (final a in cur.arrows) [_sq(a.substring(0, 2)), _sq(a.substring(2, 4))],
    ];
    return Scaffold(
      body: RoyalBackground(
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 16, 0),
              child: Row(children: [
                IconButton(onPressed: () => context.pop(), icon: const Icon(Icons.arrow_back, color: AppColors.champagne)),
                Expanded(child: Text(lesson.title.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.5, color: AppColors.champagne))),
                Text('${step + 1}/${lesson.steps.length}', style: const TextStyle(fontWeight: FontWeight.w800)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: (step + 1) / lesson.steps.length, minHeight: 5, color: AppColors.royalGold, backgroundColor: AppColors.royalGold.withAlpha(40)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: GlassCard(
                radius: 18,
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(cur.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: AppColors.champagne)),
                  const SizedBox(height: 6),
                  Text(cur.text, style: TextStyle(height: 1.35, color: inkColor(context).withAlpha(230))),
                  if (feedback.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(children: [
                      Icon(feedbackBad ? Icons.error_outline : (taskDone && cur.isTask ? Icons.check_circle : Icons.info_outline),
                          size: 18, color: feedbackBad ? const Color(0xFFFF7A7A) : (taskDone && cur.isTask ? const Color(0xFF4CD6A0) : AppColors.royalGold)),
                      const SizedBox(width: 6),
                      Expanded(child: Text(feedback, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))),
                    ]),
                  ],
                ]),
              ),
            ),
            Expanded(
              child: BoardView(
                board: s.board,
                settings: settings,
                flipped: cur.isTask && cur.fen.split(' ')[1] == 'b',
                selected: s.selected,
                targets: s.targets,
                lastFrom: s.lastFrom,
                lastTo: s.lastTo,
                checkSquare: s.checkSquare,
                mateSquare: s.mateSquare,
                event: s.event,
                highlights: hl,
                arrows: s.event == null ? arrows : const [],
                onSquareTap: _onTap,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Row(children: [
                if (step > 0) ...[
                  Expanded(child: GlossyButton(label: 'BACK', icon: Icons.arrow_back, compact: true, onPressed: () => setState(() => _loadStep(step - 1)))),
                  const SizedBox(width: 10),
                ],
                if (cur.demo.isNotEmpty) ...[
                  Expanded(child: GlossyButton(label: 'SHOW ME', icon: Icons.play_circle_outline, compact: true, onPressed: demoRunning ? null : _showMe)),
                  const SizedBox(width: 10),
                ],
                if (cur.isTask && !taskDone) ...[
                  Expanded(child: GlossyButton(label: 'RESET', icon: Icons.refresh, compact: true, onPressed: () => setState(() => _loadStep(step)))),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: GlossyButton(
                    label: step == lesson.steps.length - 1 ? 'FINISH' : 'NEXT',
                    icon: Icons.arrow_forward,
                    compact: true,
                    style: taskDone ? GlossStyle.gold : GlossStyle.navy,
                    onPressed: (taskDone && !demoRunning) ? _next : null,
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  int _sq(String n) => squareFromName(n);
}
