import 'dart:isolate';
import 'dart:math';

import 'builtin_search.dart';
import 'engine_interface.dart';

/// Pure-Dart fallback engine that runs off the UI thread in an isolate.
class BuiltinEngine implements ChessAiEngine {
  final Random _rnd = Random();

  @override
  String get name => 'Royale Engine';

  @override
  Future<bool> init() async => true;

  @override
  Future<AiMoveResult?> search(
    String fen, {
    required int depth,
    required int movetimeMs,
    int? skill,
    Map<String, int> repetitions = const {},
    int randomMarginCp = 0,
  }) async {
    final args = <String, Object>{
      'fen': fen,
      'depth': depth.clamp(1, 6).toInt(),
      'time': movetimeMs.clamp(50, 6000).toInt(),
      'margin': randomMarginCp,
      'seed': _rnd.nextInt(1 << 30) + 1,
      'reps': repetitions,
    };
    final r = await Isolate.run(() => searchEntry(args));
    final uci = r['uci'] as String;
    if (uci.isEmpty) return null;
    final white = r['white'] as int;
    int? mate;
    if (white.abs() > kMate - 100) {
      mate = white > 0 ? (kMate - white + 1) ~/ 2 : -((kMate + white + 1) ~/ 2);
    }
    return AiMoveResult(
      uci: uci,
      evalCpWhite: white.clamp(-3000, 3000).toInt(),
      mateIn: mate,
      depth: r['depth'] as int,
      engine: name,
    );
  }

  @override
  Future<void> dispose() async {}
}
