/// Result of an engine search. [evalCpWhite] is from White's perspective.
class AiMoveResult {
  final String uci;
  final int evalCpWhite;
  final int? mateIn; // positive = White mates in N, negative = Black mates
  final int depth;
  final String engine;
  const AiMoveResult({
    required this.uci,
    required this.evalCpWhite,
    this.mateIn,
    this.depth = 0,
    this.engine = '',
  });
}

abstract class ChessAiEngine {
  String get name;
  Future<bool> init();
  Future<AiMoveResult?> search(
    String fen, {
    required int depth,
    required int movetimeMs,
    int? skill,
    Map<String, int> repetitions = const {},
    int randomMarginCp = 0,
  });
  Future<void> dispose();
}
