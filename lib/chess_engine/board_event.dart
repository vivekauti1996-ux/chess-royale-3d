import 'game.dart';
import 'types.dart';

/// Describes what just happened on the board so the 3D view can animate it.
class BoardEvent {
  final int seq;
  final int from;
  final int to;
  final int piece; // moving piece code
  final int captured; // captured piece code or 0
  final int capSq; // square of captured piece (differs for en passant)
  final int rookFrom; // castling rook origin or -1
  final int rookTo;
  final int promoted; // piece type after promotion or 0
  final bool check;
  final bool undo;
  const BoardEvent({
    required this.seq,
    required this.from,
    required this.to,
    required this.piece,
    this.captured = 0,
    this.capSq = -1,
    this.rookFrom = -1,
    this.rookTo = -1,
    this.promoted = 0,
    this.check = false,
    this.undo = false,
  });
}

/// Builds the animation event for a move that has just been played on [game].
BoardEvent eventForMove(ChessGame game, MoveRecord rec, int seq) {
  final m = rec.move;
  final to = moveTo(m);
  final fl = moveFlags(m);
  var capSq = to;
  if ((fl & FLAG_EP) != 0) capSq = to + (pieceColor(rec.piece) == WHITE ? -16 : 16);
  var rookFrom = -1, rookTo = -1;
  if ((fl & FLAG_KSIDE) != 0) {
    rookFrom = to + 1;
    rookTo = to - 1;
  } else if ((fl & FLAG_QSIDE) != 0) {
    rookFrom = to - 2;
    rookTo = to + 1;
  }
  return BoardEvent(
    seq: seq,
    from: moveFrom(m),
    to: to,
    piece: rec.piece,
    captured: rec.captured,
    capSq: rec.captured != 0 ? capSq : -1,
    rookFrom: rookFrom,
    rookTo: rookTo,
    promoted: movePromo(m),
    check: game.isCheck,
  );
}
