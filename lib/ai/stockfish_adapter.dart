// Stockfish integration through the `stockfish` Flutter plugin (UCI over
// stdin/stdout). If the plugin cannot start on a device the AiService falls
// back to the built-in engine automatically.
//
// NOTE: Stockfish is GPLv3. Review licensing before publishing a closed-source
// build (see README "Licensing").
import 'dart:async';

import 'package:stockfish/stockfish.dart';

import 'engine_interface.dart';

class StockfishEngine implements ChessAiEngine {
  Stockfish? _sf;
  StreamSubscription<String>? _sub;
  final StreamController<String> _lines = StreamController<String>.broadcast();
  Future<void> _queue = Future<void>.value();
  bool _ready = false;

  @override
  String get name => 'Stockfish';

  bool get isReady => _ready;

  void _send(String cmd) {
    _sf!.stdin = cmd;
  }

  Future<String> _waitFor(String prefix, Duration timeout) {
    return _lines.stream
        .firstWhere((l) => l.startsWith(prefix))
        .timeout(timeout);
  }

  @override
  Future<bool> init() async {
    try {
      final sf = Stockfish();
      _sf = sf;
      _sub = sf.stdout.listen(_lines.add);
      final deadline = DateTime.now().add(const Duration(seconds: 10));
      while (sf.state.value != StockfishState.ready) {
        if (sf.state.value == StockfishState.error ||
            DateTime.now().isAfter(deadline)) {
          await dispose();
          return false;
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      final uciok = _waitFor('uciok', const Duration(seconds: 6));
      _send('uci');
      await uciok;
      final ready = _waitFor('readyok', const Duration(seconds: 6));
      _send('isready');
      await ready;
      _ready = true;
      return true;
    } catch (_) {
      await dispose();
      return false;
    }
  }

  Future<T> _enqueue<T>(Future<T> Function() job) {
    final c = Completer<T>();
    _queue = _queue.then((_) async {
      try {
        c.complete(await job());
      } catch (e, st) {
        c.completeError(e, st);
      }
    });
    return c.future;
  }

  @override
  Future<AiMoveResult?> search(
    String fen, {
    required int depth,
    required int movetimeMs,
    int? skill,
    Map<String, int> repetitions = const {},
    int randomMarginCp = 0,
  }) {
    if (!_ready || _sf == null) return Future<AiMoveResult?>.value(null);
    return _enqueue<AiMoveResult?>(() async {
      final whiteToMove = fen.split(' ').length > 1 ? fen.split(' ')[1] == 'w' : true;
      final level = (skill ?? 20).clamp(0, 20).toInt();
      _send('setoption name Skill Level value $level');
      _send('position fen $fen');
      var lastCp = 0;
      int? lastMate;
      var lastDepth = 0;
      final done = Completer<String>();
      final sub = _lines.stream.listen((line) {
        if (line.startsWith('info') && line.contains(' score ')) {
          final cp = RegExp(r' score cp (-?\d+)').firstMatch(line);
          final mt = RegExp(r' score mate (-?\d+)').firstMatch(line);
          final dp = RegExp(r' depth (\d+)').firstMatch(line);
          if (dp != null) lastDepth = int.parse(dp.group(1)!);
          if (cp != null) {
            lastCp = int.parse(cp.group(1)!);
            lastMate = null;
          } else if (mt != null) {
            lastMate = int.parse(mt.group(1)!);
          }
        } else if (line.startsWith('bestmove') && !done.isCompleted) {
          done.complete(line);
        }
      });
      _send('go depth $depth movetime $movetimeMs');
      String best;
      try {
        best = await done.future.timeout(Duration(milliseconds: movetimeMs + 8000));
      } on TimeoutException {
        _send('stop');
        best = await done.future.timeout(const Duration(seconds: 3), onTimeout: () => 'bestmove (none)');
      } finally {
        await sub.cancel();
      }
      final parts = best.split(' ');
      if (parts.length < 2 || parts[1] == '(none)' || parts[1] == '0000') return null;
      var cpWhite = whiteToMove ? lastCp : -lastCp;
      int? mateWhite;
      final lm = lastMate;
      if (lm != null) {
        final mw = whiteToMove ? lm : -lm;
        mateWhite = mw;
        cpWhite = mw > 0 ? 30000 : -30000;
      }
      return AiMoveResult(
        uci: parts[1],
        evalCpWhite: cpWhite.clamp(-3000, 3000).toInt(),
        mateIn: mateWhite,
        depth: lastDepth,
        engine: name,
      );
    });
  }

  @override
  Future<void> dispose() async {
    _ready = false;
    try {
      await _sub?.cancel();
      _sf?.dispose();
    } catch (_) {}
    _sf = null;
    _sub = null;
  }
}
