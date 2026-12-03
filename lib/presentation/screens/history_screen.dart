import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../ai/ai_service.dart';
import '../../ai/analysis.dart';
import '../../chess_engine/game.dart';
import '../../chess_engine/position.dart';
import '../../chess_engine/types.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/royal_widgets.dart';
import '../../data/models/models.dart';
import '../controllers/board_session.dart';
import '../controllers/game_config.dart';
import '../controllers/providers.dart';
import '../widgets/board/board_view.dart';
import 'home_screen.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final games = ref.watch(gamesProvider);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('GAME HISTORY'),
        actions: [
          IconButton(
            tooltip: 'Import PGN / FEN',
            icon: const Icon(Icons.file_download_outlined),
            onPressed: () => showImportDialog(context, ref),
          ),
        ],
      ),
      body: RoyalBackground(
        child: SafeArea(
          child: games.when(
            loading: () => const Center(child: CircularProgressIndicator(color: AppColors.royalGold)),
            error: (e, _) => Center(child: Text('Could not load history: $e')),
            data: (list) {
              if (list.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(30),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.history, size: 64, color: AppColors.royalGold),
                      const SizedBox(height: 12),
                      const Text('No games yet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Text('Finished games are stored on your device and can be replayed and exported as PGN.', textAlign: TextAlign.center, style: TextStyle(color: inkColor(context).withAlpha(170))),
                    ]),
                  ),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 64, 16, 24),
                itemCount: list.length,
                itemBuilder: (_, i) => _tile(context, ref, list[i]),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _tile(BuildContext context, WidgetRef ref, GameRecord g) {
    final o = g.outcomeForUser;
    final color = o == 1 ? const Color(0xFF4CD6A0) : (o == -1 ? const Color(0xFFFF7A7A) : AppColors.champagne);
    final label = o == null ? g.result : (o == 1 ? 'WIN' : (o == -1 ? 'LOSS' : 'DRAW'));
    final modeIcon = g.mode == GameMode.ai ? Icons.smart_toy : (g.mode == GameMode.online ? Icons.public : Icons.people);
    return Dismissible(
      key: ValueKey(g.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(color: Colors.red.withAlpha(160), borderRadius: BorderRadius.circular(22)),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (_) async {
        return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete game?'),
            content: const Text('This removes the game from your history.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
            ],
          ),
        );
      },
      onDismissed: (_) async {
        await ref.read(gameRepoProvider).delete(g.id);
        ref.read(dataVersionProvider.notifier).state++;
      },
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GlassCard(
          onTap: () => context.push('/replay', extra: g),
          child: Row(children: [
            Container(
              width: 56,
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: color), color: color.withAlpha(30)),
              child: Text(label, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: color)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${g.whiteName} vs ${g.blackName}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text('${formatDate(g.startedAt)} · ${g.plies ~/ 2 + g.plies % 2} moves · ${g.termination}', style: TextStyle(fontSize: 12, color: inkColor(context).withAlpha(170))),
                if (g.opening.isNotEmpty) Text(g.opening, style: const TextStyle(fontSize: 11, color: AppColors.royalGold)),
              ]),
            ),
            Column(children: [
              Icon(modeIcon, size: 18, color: AppColors.champagne),
              if (g.aiLevel.isNotEmpty) Text(g.aiLevel, style: const TextStyle(fontSize: 10)),
            ]),
          ]),
        ),
      ),
    );
  }
}

Future<void> showImportDialog(BuildContext context, WidgetRef ref) async {
  final c = TextEditingController();
  String? error;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Import PGN or FEN'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: c,
              minLines: 5,
              maxLines: 9,
              decoration: InputDecoration(hintText: 'Paste a PGN game or a FEN position…', errorText: error, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () async {
                  final d = await Clipboard.getData('text/plain');
                  if (d?.text != null) c.text = d!.text!;
                },
                icon: const Icon(Icons.paste, size: 18),
                label: const Text('Paste from clipboard'),
              ),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final text = c.text.trim();
              if (text.isEmpty) return;
              try {
                final looksLikeFen = !text.contains('[') && text.split('/').length == 8 && !text.contains('1.');
                if (looksLikeFen) {
                  Position.fromFen(text); // validates
                  Navigator.pop(ctx);
                  final p = ref.read(profileProvider);
                  context.push('/game',
                      extra: GameConfig(id: newSessionId(), mode: GameMode.local, whiteName: p.name, blackName: 'Opponent', initialFen: text, allowUndo: true));
                } else {
                  final g = ChessGame.fromPgn(text);
                  final tags = ChessGame.pgnTags(text);
                  final rec = GameRecord(
                    id: newSessionId(),
                    mode: GameMode.local,
                    whiteName: tags['White'] ?? 'White',
                    blackName: tags['Black'] ?? 'Black',
                    userColor: -1,
                    result: tags['Result'] ?? g.resultString,
                    termination: terminationLabel(g.termination),
                    startedAt: DateTime.now().millisecondsSinceEpoch,
                    durationSec: 0,
                    pgn: text,
                    opening: tags['Opening'] ?? '',
                    plies: g.history.length,
                  );
                  await ref.read(gameRepoProvider).save(
                      rec,
                      [
                        for (var i = 0; i < g.history.length; i++)
                          MoveRow(gameId: rec.id, ply: i, san: g.history[i].san, uci: g.history[i].uci, fenAfter: g.history[i].fenAfter),
                      ]);
                  ref.read(dataVersionProvider.notifier).state++;
                  Navigator.pop(ctx);
                  context.push('/replay', extra: rec);
                }
              } on FormatException catch (e) {
                setState(() => error = e.message);
              } catch (e) {
                setState(() => error = 'Could not read this text: $e');
              }
            },
            child: const Text('Import'),
          ),
        ],
      ),
    ),
  );
}

class ReplayScreen extends ConsumerStatefulWidget {
  final GameRecord record;
  const ReplayScreen({super.key, required this.record});

  @override
  ConsumerState<ReplayScreen> createState() => _ReplayScreenState();
}

class _ReplayScreenState extends ConsumerState<ReplayScreen> {
  late final ChessGame full;
  late BoardSession s;
  int ply = 0;
  bool playing = false;
  Timer? _timer;
  bool flipped = false;
  List<List<int>> arrows = [];
  String analysisText = '';
  bool analyzing = false;
  String? loadError;

  @override
  void initState() {
    super.initState();
    ChessGame g;
    try {
      g = ChessGame.fromPgn(widget.record.pgn);
    } catch (e) {
      g = ChessGame();
      loadError = '$e';
    }
    full = g;
    s = BoardSession(full.startFenString);
    flipped = widget.record.userColor == BLACK;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _goto(int target) {
    target = target.clamp(0, full.history.length).toInt();
    setState(() {
      arrows = [];
      analysisText = '';
      while (ply > target) {
        s.undoOne();
        ply--;
      }
      while (ply < target) {
        s.play(full.history[ply].move);
        ply++;
      }
    });
  }

  void _togglePlay() {
    if (playing) {
      _timer?.cancel();
      setState(() => playing = false);
      return;
    }
    if (ply >= full.history.length) _goto(0);
    setState(() => playing = true);
    _timer = Timer.periodic(const Duration(milliseconds: 1100), (t) {
      if (ply >= full.history.length) {
        t.cancel();
        if (mounted) setState(() => playing = false);
        return;
      }
      _goto(ply + 1);
    });
  }

  Future<void> _analyze() async {
    if (analyzing) return;
    setState(() => analyzing = true);
    final r = await ref.read(aiServiceProvider).analyze(s.game, depth: 14, timeMs: 1200);
    if (!mounted) return;
    setState(() {
      analyzing = false;
      if (r != null) {
        final mv = s.game.pos.moveFromUci(r.uci);
        if (mv != null) {
          arrows = [[moveFrom(mv), moveTo(mv)]];
          analysisText = '${describeEval(r.evalCpWhite, r.mateIn)} · best: ${s.game.pos.san(mv)}';
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final g = widget.record;
    return Scaffold(
      body: RoyalBackground(
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 0),
              child: Row(children: [
                IconButton(onPressed: () => context.pop(), icon: const Icon(Icons.arrow_back, color: AppColors.champagne)),
                Expanded(child: Text('${g.whiteName} vs ${g.blackName}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.champagne))),
                IconButton(
                  tooltip: 'Copy PGN',
                  icon: const Icon(Icons.copy, color: AppColors.champagne),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: g.pgn));
                    showToast(context, 'PGN copied to clipboard');
                  },
                ),
                IconButton(
                  tooltip: 'Copy FEN',
                  icon: const Icon(Icons.grid_on, color: AppColors.champagne),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: s.game.fen));
                    showToast(context, 'FEN of this position copied');
                  },
                ),
              ]),
            ),
            if (loadError != null) Padding(padding: const EdgeInsets.all(12), child: Text('Could not read the PGN: $loadError', style: const TextStyle(color: Colors.redAccent))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                ply == 0 ? 'Start position · ${g.result} ${g.termination}' : 'Move ${(ply + 1) ~/ 2}${ply.isOdd ? '.' : '...'} ${full.history[ply - 1].san}${analysisText.isEmpty ? '' : '\n$analysisText'}',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w700, color: inkColor(context).withAlpha(230)),
              ),
            ),
            Expanded(
              child: BoardView(
                board: s.board,
                settings: settings,
                flipped: flipped,
                lastFrom: s.lastFrom,
                lastTo: s.lastTo,
                checkSquare: s.checkSquare,
                mateSquare: s.mateSquare,
                event: s.event,
                arrows: arrows,
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: full.history.length,
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
                  child: ChoiceChip(
                    label: Text('${i.isEven ? '${i ~/ 2 + 1}.' : ''}${full.history[i].san}', style: const TextStyle(fontSize: 12)),
                    selected: ply == i + 1,
                    onSelected: (_) => _goto(i + 1),
                    selectedColor: AppColors.royalGold,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                IconButton(onPressed: () => _goto(0), icon: const Icon(Icons.skip_previous, color: AppColors.champagne)),
                IconButton(onPressed: () => _goto(ply - 1), icon: const Icon(Icons.chevron_left, size: 32, color: AppColors.champagne)),
                IconButton(
                  onPressed: _togglePlay,
                  icon: Icon(playing ? Icons.pause_circle_filled : Icons.play_circle_fill, size: 46, color: AppColors.royalGold),
                ),
                IconButton(onPressed: () => _goto(ply + 1), icon: const Icon(Icons.chevron_right, size: 32, color: AppColors.champagne)),
                IconButton(onPressed: () => _goto(full.history.length), icon: const Icon(Icons.skip_next, color: AppColors.champagne)),
                IconButton(onPressed: () => setState(() => flipped = !flipped), icon: const Icon(Icons.screen_rotation_alt_outlined, color: AppColors.champagne)),
                IconButton(
                  onPressed: _analyze,
                  icon: analyzing
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.champagne))
                      : const Icon(Icons.insights, color: AppColors.champagne),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
