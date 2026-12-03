import '../chess_engine/position.dart';
import '../chess_engine/types.dart';
import 'openings.dart';

const List<String> _names = ['', 'pawn', 'knight', 'bishop', 'rook', 'queen', 'king'];

String pieceName(int type) => _names[type];

class Threat {
  final int square;
  final int piece;
  final String text;
  const Threat(this.square, this.piece, this.text);
}

/// Pieces of [side] that can be captured profitably (undefended, or attacked
/// by a cheaper piece). Used for threat detection and hints.
List<Threat> detectThreats(Position pos, int side) {
  final res = <Threat>[];
  final enemy = 1 - side;
  for (var sq = 0; sq < 128; sq++) {
    if ((sq & 0x88) != 0) {
      sq += 7;
      continue;
    }
    final pc = pos.b[sq];
    if (pc == 0 || pieceColor(pc) != side || pieceType(pc) == KING) continue;
    final atk = pos.attackers(sq, enemy);
    if (atk.isEmpty) continue;
    final def = pos.attackers(sq, side);
    var cheapest = 100000;
    for (final a in atk) {
      final v = pieceType(pos.b[a]) == KING ? 100000 : PIECE_VALUES[pieceType(pos.b[a])];
      if (v < cheapest) cheapest = v;
    }
    final val = PIECE_VALUES[pieceType(pc)];
    if (def.isEmpty) {
      res.add(Threat(sq, pc, 'The ${pieceName(pieceType(pc))} on ${squareName(sq)} is undefended and under attack.'));
    } else if (cheapest < val) {
      res.add(Threat(sq, pc, 'The ${pieceName(pieceType(pc))} on ${squareName(sq)} can be won by a cheaper piece.'));
    }
  }
  return res;
}

/// Human-readable explanation of why [move] was played in [before].
String explainMove(Position before, int move, List<String> sanHistoryAfter) {
  final p = before.copy();
  final from = moveFrom(move);
  final to = moveTo(move);
  final pc = p.b[from];
  final t = pieceType(pc);
  final fl = moveFlags(move);
  final side = pieceColor(pc);
  final parts = <String>[];
  final capturedPiece = (fl & FLAG_EP) != 0 ? makePiece(1 - side, PAWN) : p.b[to];

  if ((fl & FLAG_KSIDE) != 0) {
    parts.add('Castles kingside, tucking the king away and activating the rook.');
  } else if ((fl & FLAG_QSIDE) != 0) {
    parts.add('Castles queenside, bringing the king to safety and the rook toward the centre.');
  } else if (movePromo(move) != 0) {
    parts.add('Promotes the pawn to a ${pieceName(movePromo(move))}, a decisive gain in material.');
  } else if (capturedPiece != 0) {
    parts.add('Captures the ${pieceName(pieceType(capturedPiece))} on ${squareName(to)}.');
  } else if (t == PAWN && (to & 7) >= 2 && (to & 7) <= 5 && ((to >> 4) == 3 || (to >> 4) == 4)) {
    parts.add('Stakes a claim in the centre with a pawn.');
  } else if ((t == KNIGHT || t == BISHOP) && (from >> 4) == (side == WHITE ? 0 : 7)) {
    parts.add('Develops the ${pieceName(t)}, bringing a minor piece into the game.');
  } else if (t == KING) {
    parts.add('Repositions the king.');
  } else if (t == ROOK && (to & 7) >= 3 && (to & 7) <= 4) {
    parts.add('Places the rook on a central file.');
  } else if (t == QUEEN) {
    parts.add('Improves the queen\'s position.');
  } else {
    parts.add('Improves the placement of the ${pieceName(t)}.');
  }

  p.make(move);
  final mate = p.inCheck() && !p.hasLegalMove();
  if (mate) {
    parts.add('This is checkmate.');
  } else if (p.inCheck()) {
    parts.add('It gives check.');
  } else {
    // Attacks created by the moved piece.
    final target = p.b[to] == 0 ? to : to;
    String? attackText;
    for (var sq = 0; sq < 128; sq++) {
      if ((sq & 0x88) != 0) {
        sq += 7;
        continue;
      }
      final op = p.b[sq];
      if (op == 0 || pieceColor(op) == side || pieceType(op) == KING) continue;
      if (!p.attackers(sq, side).contains(target)) continue;
      final defended = p.attackers(sq, 1 - side).isNotEmpty;
      if (!defended || PIECE_VALUES[pieceType(op)] > PIECE_VALUES[t]) {
        attackText = 'Now threatens the ${pieceName(pieceType(op))} on ${squareName(sq)}.';
        break;
      }
    }
    if (attackText != null) parts.add(attackText);
  }
  final opening = OpeningBook.identify(sanHistoryAfter);
  if (opening != null && sanHistoryAfter.length <= 12) {
    parts.add('Opening: ${opening.name}.');
  }
  return parts.join(' ');
}

String describeEval(int cpWhite, int? mateIn) {
  if (mateIn != null) {
    return mateIn > 0 ? 'White mates in ${mateIn.abs()}' : 'Black mates in ${mateIn.abs()}';
  }
  final pawns = cpWhite / 100.0;
  final a = pawns.abs();
  final who = pawns >= 0 ? 'White' : 'Black';
  if (a < 0.3) return 'Equal position';
  if (a < 1.0) return '$who is slightly better';
  if (a < 2.5) return '$who is clearly better';
  return '$who is winning';
}
