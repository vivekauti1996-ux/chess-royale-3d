import 'position.dart';
import 'types.dart';

class MoveRecord {
  final int move;
  final String san;
  final String fenBefore;
  final String fenAfter;
  final int piece; // moving piece code
  final int captured; // captured piece code (0 if none)
  final int timeSpentMs;
  const MoveRecord({
    required this.move,
    required this.san,
    required this.fenBefore,
    required this.fenAfter,
    required this.piece,
    required this.captured,
    this.timeSpentMs = 0,
  });

  String get uci {
    final p = movePromo(move);
    return squareName(moveFrom(move)) +
        squareName(moveTo(move)) +
        (p != 0 ? ' nbrq'[p - 1] : '');
  }
}

/// A full chess game: rules, history, result detection and PGN/FEN I/O.
class ChessGame {
  Position pos;
  final String startFenString;
  final List<MoveRecord> history = [];
  final List<String> _keys = [];
  GameResult result = GameResult.ongoing;
  Termination termination = Termination.none;

  ChessGame({String? fen})
      : startFenString = fen ?? startFen,
        pos = Position.fromFen(fen ?? startFen) {
    _keys.add(pos.key());
    _updateResult();
  }

  int get turn => pos.turn;
  bool get isOver => result != GameResult.ongoing;
  bool get isCheck => pos.inCheck();
  String get fen => pos.fen();
  int get moveCount => history.length;
  List<int> get board => pos.b;

  List<int> legalMoves() => pos.legalMoves();

  List<int> legalMovesFrom(int sq) =>
      pos.legalMoves().where((m) => moveFrom(m) == sq).toList();

  bool get isCheckmate => pos.inCheck() && !pos.hasLegalMove();
  bool get isStalemate => !pos.inCheck() && !pos.hasLegalMove();

  int get repetitionCount {
    final k = _keys.last;
    var n = 0;
    for (final x in _keys) {
      if (x == k) n++;
    }
    return n;
  }

  bool get canClaimThreefold => !isOver && repetitionCount >= 3;
  bool get canClaimFiftyMove => !isOver && pos.half >= 100;
  bool get canClaimDraw => canClaimThreefold || canClaimFiftyMove;

  /// Plays a legal move. Returns null when [move] is not legal.
  MoveRecord? play(int move, {int timeSpentMs = 0}) {
    if (isOver) return null;
    if (!pos.legalMoves().contains(move)) return null;
    final fenBefore = pos.fen();
    final piece = pos.b[moveFrom(move)];
    final san = pos.san(move);
    var captured = pos.b[moveTo(move)];
    if ((moveFlags(move) & FLAG_EP) != 0) {
      captured = makePiece(1 - pos.turn, PAWN);
    }
    pos.make(move);
    final rec = MoveRecord(
      move: move,
      san: san,
      fenBefore: fenBefore,
      fenAfter: pos.fen(),
      piece: piece,
      captured: captured,
      timeSpentMs: timeSpentMs,
    );
    history.add(rec);
    _keys.add(pos.key());
    _updateResult();
    return rec;
  }

  MoveRecord? playUci(String uci) {
    final m = pos.moveFromUci(uci);
    if (m == null) return null;
    return play(m);
  }

  MoveRecord? playSan(String san) {
    final m = pos.moveFromSan(san);
    if (m == null) return null;
    return play(m);
  }

  MoveRecord? undo() {
    if (history.isEmpty) return null;
    final rec = history.removeLast();
    pos.undo(rec.move);
    _keys.removeLast();
    result = GameResult.ongoing;
    termination = Termination.none;
    _updateResult();
    return rec;
  }

  void _updateResult() {
    result = GameResult.ongoing;
    termination = Termination.none;
    final hasMove = pos.hasLegalMove();
    if (!hasMove) {
      if (pos.inCheck()) {
        result = pos.turn == WHITE ? GameResult.blackWins : GameResult.whiteWins;
        termination = Termination.checkmate;
      } else {
        result = GameResult.draw;
        termination = Termination.stalemate;
      }
      return;
    }
    if (pos.isInsufficientMaterial) {
      result = GameResult.draw;
      termination = Termination.insufficientMaterial;
      return;
    }
    if (repetitionCount >= 5) {
      result = GameResult.draw;
      termination = Termination.fivefoldRepetition;
      return;
    }
    if (pos.half >= 150) {
      result = GameResult.draw;
      termination = Termination.seventyFiveMoveRule;
    }
  }

  /// Claims a draw by threefold repetition or the fifty-move rule.
  bool claimDraw() {
    if (canClaimThreefold) {
      result = GameResult.draw;
      termination = Termination.threefoldRepetition;
      return true;
    }
    if (canClaimFiftyMove) {
      result = GameResult.draw;
      termination = Termination.fiftyMoveRule;
      return true;
    }
    return false;
  }

  void agreeDraw() {
    if (isOver) return;
    result = GameResult.draw;
    termination = Termination.agreement;
  }

  void resign(int side) {
    if (isOver) return;
    result = side == WHITE ? GameResult.blackWins : GameResult.whiteWins;
    termination = Termination.resignation;
  }

  /// [side] ran out of time. Draw when the opponent cannot possibly mate.
  void timeout(int side) {
    if (isOver) return;
    if (_cannotMate(1 - side)) {
      result = GameResult.draw;
      termination = Termination.timeout;
      return;
    }
    result = side == WHITE ? GameResult.blackWins : GameResult.whiteWins;
    termination = Termination.timeout;
  }

  bool _cannotMate(int side) {
    // True if [side] has only a king, or a king and a single minor piece.
    var minors = 0;
    for (var sq = 0; sq < 128; sq++) {
      if ((sq & 0x88) != 0) {
        sq += 7;
        continue;
      }
      final pc = pos.b[sq];
      if (pc == 0 || pieceColor(pc) != side) continue;
      final t = pieceType(pc);
      if (t == KING) continue;
      if (t == KNIGHT || t == BISHOP) {
        minors++;
      } else {
        return false;
      }
    }
    return minors <= 1;
  }

  /// Piece codes captured by [side] (i.e. enemy pieces taken by [side]).
  List<int> capturedBy(int side) {
    final res = <int>[];
    for (final r in history) {
      if (r.captured != 0 && pieceColor(r.piece) == side) res.add(r.captured);
    }
    res.sort((a, b) => pieceType(b).compareTo(pieceType(a)));
    return res;
  }

  /// Material balance in centipawns from White's perspective.
  int get materialBalance {
    var s = 0;
    for (var sq = 0; sq < 128; sq++) {
      if ((sq & 0x88) != 0) {
        sq += 7;
        continue;
      }
      final pc = pos.b[sq];
      if (pc == 0) continue;
      final v = PIECE_VALUES[pieceType(pc)];
      s += pieceColor(pc) == WHITE ? v : -v;
    }
    return s;
  }

  String get resultString {
    switch (result) {
      case GameResult.whiteWins:
        return '1-0';
      case GameResult.blackWins:
        return '0-1';
      case GameResult.draw:
        return '1/2-1/2';
      case GameResult.ongoing:
        return '*';
    }
  }

  List<String> get sanList => history.map((e) => e.san).toList();

  /// Exports PGN with standard seven-tag roster plus FEN when non-standard.
  String toPgn({
    String white = 'White',
    String black = 'Black',
    String event = 'Chess Royale 3D',
    DateTime? date,
    String? opening,
  }) {
    final d = date ?? DateTime.now();
    final ds =
        '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';
    final sb = StringBuffer();
    sb.writeln('[Event "$event"]');
    sb.writeln('[Site "Chess Royale 3D"]');
    sb.writeln('[Date "$ds"]');
    sb.writeln('[Round "-"]');
    sb.writeln('[White "$white"]');
    sb.writeln('[Black "$black"]');
    sb.writeln('[Result "$resultString"]');
    if (opening != null && opening.isNotEmpty) sb.writeln('[Opening "$opening"]');
    if (startFenString != startFen) {
      sb.writeln('[SetUp "1"]');
      sb.writeln('[FEN "$startFenString"]');
    }
    sb.writeln();
    final startPos = Position.fromFen(startFenString);
    var moveNo = startPos.full;
    var whiteToMove = startPos.turn == WHITE;
    final tokens = <String>[];
    for (var i = 0; i < history.length; i++) {
      if (whiteToMove) {
        tokens.add('$moveNo.');
      } else if (i == 0) {
        tokens.add('$moveNo...');
      }
      tokens.add(history[i].san);
      if (!whiteToMove) moveNo++;
      whiteToMove = !whiteToMove;
    }
    tokens.add(resultString);
    sb.writeln(tokens.join(' '));
    return sb.toString();
  }

  /// Parses PGN text (first game). Throws [FormatException] on illegal moves.
  static ChessGame fromPgn(String pgn) {
    final tags = <String, String>{};
    final tagRe = RegExp(r'\[(\w+)\s+"([^"]*)"\]');
    for (final m in tagRe.allMatches(pgn)) {
      tags[m.group(1)!] = m.group(2)!;
    }
    var body = pgn.replaceAll(tagRe, ' ');
    body = body.replaceAll(RegExp(r'\{[^}]*\}'), ' ');
    body = body.replaceAll(RegExp(r';[^\n]*'), ' ');
    while (RegExp(r'\([^()]*\)').hasMatch(body)) {
      body = body.replaceAll(RegExp(r'\([^()]*\)'), ' ');
    }
    body = body.replaceAll(RegExp(r'\$\d+'), ' ');
    final game = ChessGame(fen: tags['FEN']);
    final tokens = body.split(RegExp(r'\s+'));
    for (var tk in tokens) {
      tk = tk.trim();
      if (tk.isEmpty) continue;
      if (tk == '1-0' || tk == '0-1' || tk == '1/2-1/2' || tk == '*') break;
      tk = tk.replaceAll(RegExp(r'^\d+\.+'), '');
      if (tk.isEmpty) continue;
      if (game.playSan(tk) == null) {
        throw FormatException('Illegal or unreadable move "$tk" at ply ${game.history.length + 1}');
      }
    }
    return game;
  }

  static Map<String, String> pgnTags(String pgn) {
    final tags = <String, String>{};
    for (final m in RegExp(r'\[(\w+)\s+"([^"]*)"\]').allMatches(pgn)) {
      tags[m.group(1)!] = m.group(2)!;
    }
    return tags;
  }

  /// Rebuilds a game from a start FEN and a list of UCI moves.
  static ChessGame fromUciMoves(String fen, List<String> ucis) {
    final g = ChessGame(fen: fen);
    for (final u in ucis) {
      if (g.playUci(u) == null) break;
    }
    return g;
  }
}
