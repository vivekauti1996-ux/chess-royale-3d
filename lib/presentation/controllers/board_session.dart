import 'dart:typed_data';

import '../../chess_engine/board_event.dart';
import '../../chess_engine/game.dart';
import '../../chess_engine/types.dart';

/// Selection / move helper shared by the puzzle, lesson and replay screens.
class BoardSession {
  ChessGame game;
  Uint8List board;
  int selected = -1;
  List<int> selectedMoves = [];
  BoardEvent? event;
  int _seq = 0;
  int lastFrom = -1, lastTo = -1;

  BoardSession(String fen)
      : game = ChessGame(fen: fen),
        board = Uint8List(128) {
    board = Uint8List.fromList(game.board);
  }

  void reset(String fen) {
    game = ChessGame(fen: fen);
    board = Uint8List.fromList(game.board);
    selected = -1;
    selectedMoves = [];
    event = null;
    lastFrom = -1;
    lastTo = -1;
  }

  List<int> get targets => selectedMoves.map(moveTo).toSet().toList();
  int get checkSquare => (!game.isOver && game.isCheck) ? game.pos.king[game.turn] : -1;
  int get mateSquare => game.termination == Termination.checkmate ? game.pos.king[game.turn] : -1;

  void clearSelection() {
    selected = -1;
    selectedMoves = [];
  }

  /// Handles a tap. Returns the candidate moves if the tap completed a move
  /// (more than one for promotions), otherwise null.
  List<int>? tap(int sq) {
    if (game.isOver) return null;
    if (selected >= 0) {
      final moves = selectedMoves.where((m) => moveTo(m) == sq).toList();
      if (moves.isNotEmpty) return moves;
    }
    final pc = game.board[sq];
    if (pc != 0 && pieceColor(pc) == game.turn) {
      if (selected == sq) {
        clearSelection();
      } else {
        selected = sq;
        selectedMoves = game.legalMovesFrom(sq);
      }
    } else {
      clearSelection();
    }
    return null;
  }

  MoveRecord? play(int move) {
    final rec = game.play(move);
    if (rec == null) return null;
    event = eventForMove(game, rec, ++_seq);
    board = Uint8List.fromList(game.board);
    lastFrom = moveFrom(move);
    lastTo = moveTo(move);
    clearSelection();
    return rec;
  }

  MoveRecord? playUci(String uci) {
    final m = game.pos.moveFromUci(uci);
    if (m == null) return null;
    return play(m);
  }

  /// Undo one ply (used by replay stepping).
  void undoOne() {
    final r = game.undo();
    if (r == null) return;
    board = Uint8List.fromList(game.board);
    event = BoardEvent(seq: ++_seq, from: moveFrom(r.move), to: moveTo(r.move), piece: r.piece, undo: true);
    if (game.history.isEmpty) {
      lastFrom = -1;
      lastTo = -1;
    } else {
      lastFrom = moveFrom(game.history.last.move);
      lastTo = moveTo(game.history.last.move);
    }
    clearSelection();
  }

  bool deliversMate(int move) {
    game.pos.make(move);
    final mate = game.pos.inCheck() && !game.pos.hasLegalMove();
    game.pos.undo(move);
    return mate;
  }
}
