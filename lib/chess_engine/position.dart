import 'dart:typed_data';

import 'types.dart';

/// Mutable chess position with legal move generation (0x88 mailbox).
/// Validated against standard perft suites (see test/perft_test.dart).
class Position {
  final Uint8List b = Uint8List(128);
  int turn = WHITE;
  int castling = 0; // 1=WK 2=WQ 4=BK 8=BQ
  int ep = -1;
  int half = 0;
  int full = 1;
  final List<int> king = [4, 116];
  final List<int> _stack = <int>[];

  Position();

  factory Position.start() => Position.fromFen(startFen);

  Position copy() {
    final p = Position();
    p.b.setAll(0, b);
    p.turn = turn;
    p.castling = castling;
    p.ep = ep;
    p.half = half;
    p.full = full;
    p.king[0] = king[0];
    p.king[1] = king[1];
    return p;
  }

  /// Parses a FEN string. Throws [FormatException] on invalid input.
  factory Position.fromFen(String fen) {
    final p = Position();
    final parts = fen.trim().split(RegExp(r'\s+'));
    if (parts.length < 4) throw const FormatException('Invalid FEN: too few fields');
    final rows = parts[0].split('/');
    if (rows.length != 8) throw const FormatException('Invalid FEN: need 8 ranks');
    const map = {'p': 1, 'n': 2, 'b': 3, 'r': 4, 'q': 5, 'k': 6};
    var kings = [0, 0];
    for (var r = 0; r < 8; r++) {
      var f = 0;
      final rank = 7 - r;
      for (final ch in rows[r].split('')) {
        final d = int.tryParse(ch);
        if (d != null) {
          if (d < 1 || d > 8) throw const FormatException('Invalid FEN digit');
          f += d;
        } else {
          final lower = ch.toLowerCase();
          final t = map[lower];
          if (t == null || f > 7) throw const FormatException('Invalid FEN piece');
          final pc = t | (ch == lower ? 8 : 0);
          final sq = rank * 16 + f;
          p.b[sq] = pc;
          if (t == KING) {
            p.king[pc >> 3] = sq;
            kings[pc >> 3]++;
          }
          f++;
        }
      }
      if (f != 8) throw const FormatException('Invalid FEN rank length');
    }
    if (kings[0] != 1 || kings[1] != 1) {
      throw const FormatException('Invalid FEN: each side needs exactly one king');
    }
    p.turn = parts[1] == 'b' ? BLACK : WHITE;
    var c = 0;
    for (final ch in parts[2].split('')) {
      if (ch == 'K') c |= 1;
      if (ch == 'Q') c |= 2;
      if (ch == 'k') c |= 4;
      if (ch == 'q') c |= 8;
    }
    p.castling = c;
    p.ep = parts[3] != '-' && parts[3].length == 2 ? squareFromName(parts[3]) : -1;
    p.half = parts.length > 4 ? (int.tryParse(parts[4]) ?? 0) : 0;
    p.full = parts.length > 5 ? (int.tryParse(parts[5]) ?? 1) : 1;
    // The side not to move must not be in check.
    if (p.isAttacked(p.king[1 - p.turn], p.turn)) {
      throw const FormatException('Invalid FEN: opponent king is in check');
    }
    return p;
  }

  String fen() {
    final sb = StringBuffer();
    const letters = ' PNBRQK';
    for (var rank = 7; rank >= 0; rank--) {
      var e = 0;
      for (var f = 0; f < 8; f++) {
        final pc = b[rank * 16 + f];
        if (pc == 0) {
          e++;
        } else {
          if (e > 0) {
            sb.write(e);
            e = 0;
          }
          final l = letters[pc & 7];
          sb.write((pc >> 3) == 1 ? l.toLowerCase() : l);
        }
      }
      if (e > 0) sb.write(e);
      if (rank > 0) sb.write('/');
    }
    var c = '';
    if (castling & 1 != 0) c += 'K';
    if (castling & 2 != 0) c += 'Q';
    if (castling & 4 != 0) c += 'k';
    if (castling & 8 != 0) c += 'q';
    final epStr = (ep >= 0 && _epCapturable()) ? squareName(ep) : '-';
    return '${sb.toString()} ${turn == BLACK ? 'b' : 'w'} ${c.isEmpty ? '-' : c} $epStr $half $full';
  }

  /// Position identity used for repetition detection (first four FEN fields).
  String key() => fen().split(' ').sublist(0, 4).join(' ');

  bool _epCapturable() {
    if (ep < 0) return false;
    final pawn = makePiece(turn, PAWN);
    final d = turn == WHITE ? -16 : 16;
    for (final s in [ep + d - 1, ep + d + 1]) {
      if ((s & 0x88) == 0 && b[s] == pawn) {
        // must be legal: verify by trial
        return true;
      }
    }
    return false;
  }

  bool isAttacked(int sq, int by) {
    final pawn = makePiece(by, PAWN);
    final pd = by == WHITE ? const [-15, -17] : const [15, 17];
    for (final d in pd) {
      final s = sq + d;
      if ((s & 0x88) == 0 && b[s] == pawn) return true;
    }
    final kn = makePiece(by, KNIGHT);
    for (final d in KNIGHT_DIRS) {
      final s = sq + d;
      if ((s & 0x88) == 0 && b[s] == kn) return true;
    }
    final kg = makePiece(by, KING);
    for (final d in KING_DIRS) {
      final s = sq + d;
      if ((s & 0x88) == 0 && b[s] == kg) return true;
    }
    final bi = makePiece(by, BISHOP);
    final ro = makePiece(by, ROOK);
    final qu = makePiece(by, QUEEN);
    for (final d in BISHOP_DIRS) {
      var s = sq + d;
      while ((s & 0x88) == 0) {
        final p = b[s];
        if (p != 0) {
          if (p == bi || p == qu) return true;
          break;
        }
        s += d;
      }
    }
    for (final d in ROOK_DIRS) {
      var s = sq + d;
      while ((s & 0x88) == 0) {
        final p = b[s];
        if (p != 0) {
          if (p == ro || p == qu) return true;
          break;
        }
        s += d;
      }
    }
    return false;
  }

  /// Squares of all [by]-coloured pieces attacking [sq].
  List<int> attackers(int sq, int by) {
    final res = <int>[];
    final pawn = makePiece(by, PAWN);
    final pd = by == WHITE ? const [-15, -17] : const [15, 17];
    for (final d in pd) {
      final s = sq + d;
      if ((s & 0x88) == 0 && b[s] == pawn) res.add(s);
    }
    final kn = makePiece(by, KNIGHT);
    for (final d in KNIGHT_DIRS) {
      final s = sq + d;
      if ((s & 0x88) == 0 && b[s] == kn) res.add(s);
    }
    final kg = makePiece(by, KING);
    for (final d in KING_DIRS) {
      final s = sq + d;
      if ((s & 0x88) == 0 && b[s] == kg) res.add(s);
    }
    final bi = makePiece(by, BISHOP);
    final ro = makePiece(by, ROOK);
    final qu = makePiece(by, QUEEN);
    for (final d in BISHOP_DIRS) {
      var s = sq + d;
      while ((s & 0x88) == 0) {
        final p = b[s];
        if (p != 0) {
          if (p == bi || p == qu) res.add(s);
          break;
        }
        s += d;
      }
    }
    for (final d in ROOK_DIRS) {
      var s = sq + d;
      while ((s & 0x88) == 0) {
        final p = b[s];
        if (p != 0) {
          if (p == ro || p == qu) res.add(s);
          break;
        }
        s += d;
      }
    }
    return res;
  }

  bool inCheck() => isAttacked(king[turn], 1 - turn);

  /// Pseudo-legal moves (may leave own king in check).
  List<int> pseudoMoves({bool capturesOnly = false}) {
    final out = <int>[];
    final us = turn;
    for (var sq = 0; sq < 128; sq++) {
      if ((sq & 0x88) != 0) {
        sq += 7;
        continue;
      }
      final pc = b[sq];
      if (pc == 0 || (pc >> 3) != us) continue;
      final t = pc & 7;
      if (t == PAWN) {
        final dir = us == WHITE ? 16 : -16;
        final startRank = us == WHITE ? 1 : 6;
        final promoRank = us == WHITE ? 6 : 1;
        final r = sq >> 4;
        final one = sq + dir;
        if ((one & 0x88) == 0 && b[one] == 0) {
          if (r == promoRank) {
            for (final pr in const [QUEEN, ROOK, BISHOP, KNIGHT]) {
              out.add(makeMove(sq, one, pr, 0));
            }
          } else if (!capturesOnly) {
            out.add(makeMove(sq, one, 0, 0));
            if (r == startRank) {
              final two = one + dir;
              if (b[two] == 0) out.add(makeMove(sq, two, 0, FLAG_DOUBLE));
            }
          }
        }
        for (final dd in [dir - 1, dir + 1]) {
          final to = sq + dd;
          if ((to & 0x88) != 0) continue;
          final tp = b[to];
          if (tp != 0 && (tp >> 3) != us) {
            if (r == promoRank) {
              for (final pr in const [QUEEN, ROOK, BISHOP, KNIGHT]) {
                out.add(makeMove(sq, to, pr, FLAG_CAPTURE));
              }
            } else {
              out.add(makeMove(sq, to, 0, FLAG_CAPTURE));
            }
          } else if (tp == 0 && to == ep) {
            out.add(makeMove(sq, to, 0, FLAG_EP | FLAG_CAPTURE));
          }
        }
      } else if (t == KNIGHT || t == KING) {
        final dirs = t == KNIGHT ? KNIGHT_DIRS : KING_DIRS;
        for (final d in dirs) {
          final to = sq + d;
          if ((to & 0x88) != 0) continue;
          final tp = b[to];
          if (tp == 0) {
            if (!capturesOnly) out.add(makeMove(sq, to, 0, 0));
          } else if ((tp >> 3) != us) {
            out.add(makeMove(sq, to, 0, FLAG_CAPTURE));
          }
        }
        if (t == KING && !capturesOnly) {
          final base = us == WHITE ? 4 : 116;
          if (sq == base && !isAttacked(sq, 1 - us)) {
            final ks = us == WHITE ? 1 : 4;
            final qs = us == WHITE ? 2 : 8;
            final rook = makePiece(us, ROOK);
            if ((castling & ks) != 0 &&
                b[base + 1] == 0 &&
                b[base + 2] == 0 &&
                b[base + 3] == rook &&
                !isAttacked(base + 1, 1 - us) &&
                !isAttacked(base + 2, 1 - us)) {
              out.add(makeMove(sq, base + 2, 0, FLAG_KSIDE));
            }
            if ((castling & qs) != 0 &&
                b[base - 1] == 0 &&
                b[base - 2] == 0 &&
                b[base - 3] == 0 &&
                b[base - 4] == rook &&
                !isAttacked(base - 1, 1 - us) &&
                !isAttacked(base - 2, 1 - us)) {
              out.add(makeMove(sq, base - 2, 0, FLAG_QSIDE));
            }
          }
        }
      } else {
        final dirs = t == BISHOP
            ? BISHOP_DIRS
            : (t == ROOK ? ROOK_DIRS : KING_DIRS);
        for (final d in dirs) {
          var to = sq + d;
          while ((to & 0x88) == 0) {
            final tp = b[to];
            if (tp == 0) {
              if (!capturesOnly) out.add(makeMove(sq, to, 0, 0));
            } else {
              if ((tp >> 3) != us) out.add(makeMove(sq, to, 0, FLAG_CAPTURE));
              break;
            }
            to += d;
          }
        }
      }
    }
    return out;
  }

  /// Applies [m]; it must be pseudo-legal. Use [undo] to revert.
  void make(int m) {
    final from = moveFrom(m);
    final to = moveTo(m);
    final promo = movePromo(m);
    final fl = moveFlags(m);
    final pc = b[from];
    final us = turn;
    var captured = b[to];
    var capSq = to;
    if ((fl & FLAG_EP) != 0) {
      capSq = to + (us == WHITE ? -16 : 16);
      captured = b[capSq];
      b[capSq] = 0;
    }
    _stack.addAll([captured, castling, ep, half, capSq]);
    b[to] = promo != 0 ? makePiece(us, promo) : pc;
    b[from] = 0;
    if ((fl & FLAG_KSIDE) != 0) {
      b[to - 1] = b[to + 1];
      b[to + 1] = 0;
    }
    if ((fl & FLAG_QSIDE) != 0) {
      b[to + 1] = b[to - 2];
      b[to - 2] = 0;
    }
    if ((pc & 7) == KING) king[us] = to;
    var c = castling;
    if (from == 4 || to == 4) c &= ~3;
    if (from == 116 || to == 116) c &= ~12;
    if (from == 0 || to == 0) c &= ~2;
    if (from == 7 || to == 7) c &= ~1;
    if (from == 112 || to == 112) c &= ~8;
    if (from == 119 || to == 119) c &= ~4;
    castling = c;
    ep = (fl & FLAG_DOUBLE) != 0 ? (from + to) >> 1 : -1;
    half = ((pc & 7) == PAWN || captured != 0) ? 0 : half + 1;
    if (us == BLACK) full++;
    turn = 1 - us;
  }

  void undo(int m) {
    final from = moveFrom(m);
    final to = moveTo(m);
    final promo = movePromo(m);
    final fl = moveFlags(m);
    final capSq = _stack.removeLast();
    final h = _stack.removeLast();
    final e = _stack.removeLast();
    final c = _stack.removeLast();
    final captured = _stack.removeLast();
    turn = 1 - turn;
    final us = turn;
    if (us == BLACK) full--;
    castling = c;
    ep = e;
    half = h;
    final pc = promo != 0 ? makePiece(us, PAWN) : b[to];
    b[from] = pc;
    b[to] = 0;
    if ((fl & FLAG_EP) != 0) {
      b[capSq] = captured;
    } else {
      b[to] = captured;
    }
    if ((fl & FLAG_KSIDE) != 0) {
      b[to + 1] = b[to - 1];
      b[to - 1] = 0;
    }
    if ((fl & FLAG_QSIDE) != 0) {
      b[to - 2] = b[to + 1];
      b[to + 1] = 0;
    }
    if ((pc & 7) == KING) king[us] = from;
  }

  List<int> legalMoves() {
    final res = <int>[];
    final us = turn;
    for (final m in pseudoMoves()) {
      make(m);
      if (!isAttacked(king[us], 1 - us)) res.add(m);
      undo(m);
    }
    return res;
  }

  bool hasLegalMove() {
    final us = turn;
    for (final m in pseudoMoves()) {
      make(m);
      final ok = !isAttacked(king[us], 1 - us);
      undo(m);
      if (ok) return true;
    }
    return false;
  }

  int perft(int depth) {
    if (depth == 0) return 1;
    var n = 0;
    for (final m in legalMoves()) {
      make(m);
      n += perft(depth - 1);
      undo(m);
    }
    return n;
  }

  String uci(int m) {
    final p = movePromo(m);
    return squareName(moveFrom(m)) +
        squareName(moveTo(m)) +
        (p != 0 ? ' nbrq'[p - 1] : '');
  }

  /// Finds the legal move matching a UCI string like "e2e4" or "e7e8q".
  int? moveFromUci(String s) {
    if (s.length < 4) return null;
    final from = squareFromName(s.substring(0, 2));
    final to = squareFromName(s.substring(2, 4));
    var promo = 0;
    if (s.length > 4) {
      promo = ' nbrq'.indexOf(s[4].toLowerCase());
      if (promo < 0) promo = 0;
      promo = promo == 0 ? 0 : promo + 1;
    }
    for (final m in legalMoves()) {
      if (moveFrom(m) == from && moveTo(m) == to && movePromo(m) == promo) return m;
    }
    return null;
  }

  /// Standard algebraic notation for a legal move in the current position.
  String san(int m) {
    final fl = moveFlags(m);
    var s = '';
    if ((fl & FLAG_KSIDE) != 0) {
      s = 'O-O';
    } else if ((fl & FLAG_QSIDE) != 0) {
      s = 'O-O-O';
    } else {
      final from = moveFrom(m);
      final to = moveTo(m);
      final pc = b[from];
      final t = pc & 7;
      if (t != PAWN) {
        s += pieceLetter(t);
        var amb = false, sameFile = false, sameRank = false;
        for (final o in legalMoves()) {
          if (o == m) continue;
          final of = moveFrom(o);
          if (moveTo(o) == to && of != from && (b[of] & 15) == (pc & 15)) {
            amb = true;
            if ((of & 7) == (from & 7)) sameFile = true;
            if ((of >> 4) == (from >> 4)) sameRank = true;
          }
        }
        if (amb) {
          if (!sameFile) {
            s += 'abcdefgh'[from & 7];
          } else if (!sameRank) {
            s += ((from >> 4) + 1).toString();
          } else {
            s += squareName(from);
          }
        }
      } else if ((fl & FLAG_CAPTURE) != 0) {
        s += 'abcdefgh'[from & 7];
      }
      if ((fl & FLAG_CAPTURE) != 0) s += 'x';
      s += squareName(to);
      if (movePromo(m) != 0) s += '=${pieceLetter(movePromo(m))}';
    }
    make(m);
    if (inCheck()) s += hasLegalMove() ? '+' : '#';
    undo(m);
    return s;
  }

  /// Parses SAN (tolerates check marks, annotations and 0-0 castling).
  int? moveFromSan(String raw) {
    var s = raw.replaceAll(RegExp(r'[+#!?]+'), '').replaceAll('0', 'O').trim();
    if (s.isEmpty) return null;
    s = s.replaceAll('e.p.', '').trim();
    for (final m in legalMoves()) {
      final cand = san(m).replaceAll(RegExp(r'[+#]'), '');
      if (cand == s) return m;
    }
    // Tolerate missing "=" in promotions (e8Q).
    for (final m in legalMoves()) {
      final cand = san(m).replaceAll(RegExp(r'[+#=]'), '');
      if (cand == s.replaceAll('=', '')) return m;
    }
    return null;
  }

  bool get isInsufficientMaterial {
    var minors = 0;
    final bishopColors = <int>{};
    var others = 0;
    for (var sq = 0; sq < 128; sq++) {
      if ((sq & 0x88) != 0) {
        sq += 7;
        continue;
      }
      final pc = b[sq];
      if (pc == 0) continue;
      final t = pc & 7;
      if (t == KING) continue;
      if (t == KNIGHT) {
        minors++;
        others++;
      } else if (t == BISHOP) {
        minors++;
        bishopColors.add(((sq >> 4) + (sq & 7)) & 1);
      } else {
        return false;
      }
    }
    if (minors == 0) return true;
    if (minors == 1) return true;
    if (others == 0 && bishopColors.length == 1) return true;
    return false;
  }
}
