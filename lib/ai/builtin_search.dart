import 'dart:math';

import '../chess_engine/position.dart';
import '../chess_engine/types.dart';

/// Self-contained alpha-beta searcher. Pure Dart so it can run in an isolate.
/// Used as the offline fallback when the native Stockfish binary is unavailable.
const int kMate = 30000;

const List<int> _pstP = [
  0, 0, 0, 0, 0, 0, 0, 0, 50, 50, 50, 50, 50, 50, 50, 50, 10, 10, 20, 30, 30, 20, 10, 10,
  5, 5, 10, 25, 25, 10, 5, 5, 0, 0, 0, 20, 20, 0, 0, 0, 5, -5, -10, 0, 0, -10, -5, 5,
  5, 10, 10, -20, -20, 10, 10, 5, 0, 0, 0, 0, 0, 0, 0, 0
];
const List<int> _pstN = [
  -50, -40, -30, -30, -30, -30, -40, -50, -40, -20, 0, 0, 0, 0, -20, -40, -30, 0, 10, 15, 15, 10, 0, -30,
  -30, 5, 15, 20, 20, 15, 5, -30, -30, 0, 15, 20, 20, 15, 0, -30, -30, 5, 10, 15, 15, 10, 5, -30,
  -40, -20, 0, 5, 5, 0, -20, -40, -50, -40, -30, -30, -30, -30, -40, -50
];
const List<int> _pstB = [
  -20, -10, -10, -10, -10, -10, -10, -20, -10, 0, 0, 0, 0, 0, 0, -10, -10, 0, 5, 10, 10, 5, 0, -10,
  -10, 5, 5, 10, 10, 5, 5, -10, -10, 0, 10, 10, 10, 10, 0, -10, -10, 10, 10, 10, 10, 10, 10, -10,
  -10, 5, 0, 0, 0, 0, 5, -10, -20, -10, -10, -10, -10, -10, -10, -20
];
const List<int> _pstR = [
  0, 0, 0, 0, 0, 0, 0, 0, 5, 10, 10, 10, 10, 10, 10, 5, -5, 0, 0, 0, 0, 0, 0, -5,
  -5, 0, 0, 0, 0, 0, 0, -5, -5, 0, 0, 0, 0, 0, 0, -5, -5, 0, 0, 0, 0, 0, 0, -5,
  -5, 0, 0, 0, 0, 0, 0, -5, 0, 0, 0, 5, 5, 0, 0, 0
];
const List<int> _pstQ = [
  -20, -10, -10, -5, -5, -10, -10, -20, -10, 0, 0, 0, 0, 0, 0, -10, -10, 0, 5, 5, 5, 5, 0, -10,
  -5, 0, 5, 5, 5, 5, 0, -5, 0, 0, 5, 5, 5, 5, 0, -5, -10, 5, 5, 5, 5, 5, 0, -10,
  -10, 0, 5, 0, 0, 0, 0, -10, -20, -10, -10, -5, -5, -10, -10, -20
];
const List<int> _pstK = [
  -30, -40, -40, -50, -50, -40, -40, -30, -30, -40, -40, -50, -50, -40, -40, -30, -30, -40, -40, -50, -50, -40, -40, -30,
  -30, -40, -40, -50, -50, -40, -40, -30, -20, -30, -30, -40, -40, -30, -30, -20, -10, -20, -20, -20, -20, -20, -20, -10,
  20, 20, 0, 0, 0, 0, 20, 20, 20, 30, 10, 0, 0, 10, 30, 20
];
const List<List<int>> _pst = [[], _pstP, _pstN, _pstB, _pstR, _pstQ, _pstK];

class SearchResult {
  final int move; // 0 when no legal move
  final int score; // centipawns, side-to-move perspective
  final int depth;
  final List<int> pv;
  const SearchResult(this.move, this.score, this.depth, this.pv);
}

/// Static evaluation from the side-to-move perspective.
int evaluatePosition(Position p) {
  var s = 0;
  for (var sq = 0; sq < 128; sq++) {
    if ((sq & 0x88) != 0) {
      sq += 7;
      continue;
    }
    final pc = p.b[sq];
    if (pc == 0) continue;
    final t = pc & 7;
    final c = pc >> 3;
    final f = sq & 7;
    final r = sq >> 4;
    final idx = c == WHITE ? (7 - r) * 8 + f : r * 8 + f;
    final v = PIECE_VALUES[t] + _pst[t][idx];
    s += c == WHITE ? v : -v;
  }
  return p.turn == WHITE ? s : -s;
}

class _Searcher {
  final Position p;
  final Stopwatch sw = Stopwatch()..start();
  final int timeLimitMs;
  bool stopped = false;
  int nodes = 0;
  _Searcher(this.p, this.timeLimitMs);

  void _check() {
    if ((nodes & 2047) == 0 && sw.elapsedMilliseconds >= timeLimitMs) stopped = true;
  }

  List<int> _order(List<int> moves) {
    final scored = <List<int>>[];
    for (final m in moves) {
      var sc = 0;
      if ((moveFlags(m) & FLAG_CAPTURE) != 0) {
        var v = p.b[moveTo(m)] & 7;
        if (v == 0) v = PAWN;
        final a = p.b[moveFrom(m)] & 7;
        sc = 10000 + PIECE_VALUES[v] * 10 - PIECE_VALUES[a] ~/ 10;
      }
      if (movePromo(m) != 0) sc += PIECE_VALUES[movePromo(m)] * 10;
      scored.add([sc, m]);
    }
    scored.sort((a, b) => b[0].compareTo(a[0]));
    return scored.map((e) => e[1]).toList();
  }

  int qs(int alpha, int beta) {
    nodes++;
    _check();
    if (stopped) return 0;
    final stand = evaluatePosition(p);
    if (stand >= beta) return beta;
    if (stand > alpha) alpha = stand;
    final us = p.turn;
    for (final m in _order(p.pseudoMoves(capturesOnly: true))) {
      p.make(m);
      if (p.isAttacked(p.king[us], 1 - us)) {
        p.undo(m);
        continue;
      }
      final sc = -qs(-beta, -alpha);
      p.undo(m);
      if (stopped) return 0;
      if (sc >= beta) return beta;
      if (sc > alpha) alpha = sc;
    }
    return alpha;
  }

  int negamax(int depth, int alpha, int beta, int ply) {
    nodes++;
    _check();
    if (stopped) return 0;
    if (depth <= 0) return qs(alpha, beta);
    final inCheck = p.inCheck();
    if (inCheck) depth++;
    final moves = _order(p.legalMoves());
    if (moves.isEmpty) return inCheck ? -kMate + ply : 0;
    if (p.half >= 100) return 0;
    for (final m in moves) {
      p.make(m);
      final sc = -negamax(depth - 1, -beta, -alpha, ply + 1);
      p.undo(m);
      if (stopped) return 0;
      if (sc >= beta) return beta;
      if (sc > alpha) alpha = sc;
    }
    return alpha;
  }
}

/// Iterative deepening search. [randomMarginCp] > 0 picks randomly among root
/// moves within that margin of the best (used for weaker difficulty levels).
SearchResult searchBest(
  Position p, {
  int maxDepth = 4,
  int timeMs = 1500,
  int randomMarginCp = 0,
  int seed = 0,
  Map<String, int> repetitionCounts = const {},
}) {
  final s = _Searcher(p, timeMs);
  final rootMoves = p.legalMoves();
  if (rootMoves.isEmpty) return const SearchResult(0, 0, 0, []);
  if (rootMoves.length == 1) {
    return SearchResult(rootMoves.first, evaluatePosition(p), 0, [rootMoves.first]);
  }
  var ordered = s._order(rootMoves);
  var bestScores = <int, int>{for (final m in ordered) m: 0};
  var completedDepth = 0;
  for (var d = 1; d <= maxDepth; d++) {
    final scores = <int, int>{};
    for (final m in ordered) {
      p.make(m);
      var sc = -s.negamax(d - 1, -1000000, 1000000, 1);
      if (!s.stopped) {
        final cnt = repetitionCounts[p.key()] ?? 0;
        if (cnt >= 2 && sc > 0) sc = 0;
      }
      p.undo(m);
      if (s.stopped) break;
      scores[m] = sc;
    }
    if (s.stopped) break;
    bestScores = scores;
    completedDepth = d;
    ordered = scores.keys.toList()..sort((a, b) => scores[b]!.compareTo(scores[a]!));
    if (scores[ordered.first]!.abs() > kMate - 100) break;
  }
  ordered = bestScores.keys.toList()..sort((a, b) => bestScores[b]!.compareTo(bestScores[a]!));
  var chosen = ordered.first;
  if (randomMarginCp > 0) {
    final top = bestScores[chosen]!;
    final pool = ordered.where((m) => top - bestScores[m]! <= randomMarginCp).toList();
    chosen = pool[Random(seed == 0 ? null : seed).nextInt(pool.length)];
  }
  return SearchResult(chosen, bestScores[chosen]!, completedDepth, [chosen]);
}

/// Entry point for `Isolate.run` / `compute`: all values are sendable.
Map<String, Object> searchEntry(Map<String, Object> a) {
  final p = Position.fromFen(a['fen'] as String);
  final reps = (a['reps'] as Map?)?.cast<String, int>() ?? const <String, int>{};
  final r = searchBest(
    p,
    maxDepth: a['depth'] as int,
    timeMs: a['time'] as int,
    randomMarginCp: a['margin'] as int,
    seed: a['seed'] as int,
    repetitionCounts: reps,
  );
  return {
    'uci': r.move == 0 ? '' : p.uci(r.move),
    'score': r.score,
    'depth': r.depth,
    'white': p.turn == WHITE ? r.score : -r.score,
  };
}
