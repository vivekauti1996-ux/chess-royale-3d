import 'dart:math';

import '../chess_engine/game.dart';
import '../chess_engine/types.dart';
import 'builtin_engine.dart';
import 'engine_interface.dart';
import 'openings.dart';
import 'stockfish_adapter.dart';

enum AiLevel {
  beginner('Beginner', 600, 0, 1, 80, 2, 300, 250),
  easy('Easy', 900, 3, 3, 150, 2, 500, 120),
  medium('Medium', 1300, 7, 6, 300, 3, 900, 60),
  hard('Hard', 1700, 11, 9, 600, 4, 1500, 20),
  expert('Expert', 2000, 15, 12, 1000, 4, 2200, 0),
  master('Master', 2400, 18, 16, 1500, 5, 3000, 0),
  grandmaster('Grandmaster', 2800, 20, 22, 2500, 5, 4000, 0);

  final String label;
  final int approxElo;
  final int skill;
  final int sfDepth;
  final int sfMoveTime;
  final int fbDepth;
  final int fbTime;
  final int fbMargin;
  const AiLevel(this.label, this.approxElo, this.skill, this.sfDepth,
      this.sfMoveTime, this.fbDepth, this.fbTime, this.fbMargin);
}

/// Facade used by the UI: Stockfish first, built-in engine as safety net.
class AiService {
  final StockfishEngine _stockfish = StockfishEngine();
  final BuiltinEngine _builtin = BuiltinEngine();
  Future<void>? _init;
  bool stockfishReady = false;
  final Random _rnd = Random();

  Future<void> init() => _init ??= _doInit();

  Future<void> _doInit() async {
    try {
      stockfishReady = await _stockfish.init();
    } catch (_) {
      stockfishReady = false;
    }
  }

  String get engineName => stockfishReady ? 'Stockfish' : _builtin.name;

  Map<String, int> _reps(ChessGame g) {
    final m = <String, int>{};
    // Re-derive keys from history FENs (first 4 fields).
    for (final r in g.history) {
      final k = r.fenAfter.split(' ').sublist(0, 4).join(' ');
      m[k] = (m[k] ?? 0) + 1;
    }
    return m;
  }

  /// Chooses a move for the side to move at the given [level].
  Future<AiMoveResult?> chooseMove(ChessGame g, AiLevel level) async {
    await init();
    // Opening book for Medium and above (variety, instant replies).
    if (level.index >= AiLevel.medium.index && g.history.length < 8) {
      final san = OpeningBook.suggest(g.sanList, rnd: _rnd);
      if (san != null) {
        final mv = g.pos.moveFromSan(san);
        if (mv != null) {
          await Future<void>.delayed(Duration(milliseconds: 300 + _rnd.nextInt(500)));
          return AiMoveResult(
              uci: g.pos.uci(mv), evalCpWhite: 0, engine: 'Opening book');
        }
      }
    }
    AiMoveResult? r;
    if (stockfishReady) {
      r = await _stockfish.search(g.fen,
          depth: level.sfDepth, movetimeMs: level.sfMoveTime, skill: level.skill);
    }
    r ??= await _builtin.search(g.fen,
        depth: level.fbDepth,
        movetimeMs: level.fbTime,
        repetitions: _reps(g),
        randomMarginCp: level.fbMargin);
    if (r != null && g.pos.moveFromUci(r.uci) == null) {
      // Engine returned something illegal: never trust it, use fallback.
      r = await _builtin.search(g.fen,
          depth: 3, movetimeMs: 800, repetitions: _reps(g));
    }
    return r;
  }

  /// Full-strength analysis used by hints and the evaluation bar.
  Future<AiMoveResult?> analyze(ChessGame g, {int depth = 14, int timeMs = 1200}) async {
    await init();
    AiMoveResult? r;
    if (stockfishReady) {
      r = await _stockfish.search(g.fen, depth: depth, movetimeMs: timeMs, skill: 20);
    }
    r ??= await _builtin.search(g.fen,
        depth: 4, movetimeMs: min(timeMs, 1500), repetitions: _reps(g));
    return r;
  }

  Future<void> dispose() async {
    await _stockfish.dispose();
  }
}
