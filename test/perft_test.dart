import 'package:flutter_test/flutter_test.dart';
import 'package:chess_royale_3d/chess_engine/position.dart';
import 'package:chess_royale_3d/chess_engine/game.dart';
import 'package:chess_royale_3d/chess_engine/types.dart';

void main() {
  group('perft (standard reference positions)', () {
    final cases = <List<Object>>[
      ['rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1', [20, 400, 8902, 197281]],
      ['r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1', [48, 2039, 97862]],
      ['8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1', [14, 191, 2812, 43238]],
      ['r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1', [6, 264, 9467]],
      ['rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8', [44, 1486, 62379]],
      ['r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10', [46, 2079, 89890]],
    ];
    for (final c in cases) {
      test(c[0] as String, () {
        final expected = c[1] as List<int>;
        final p = Position.fromFen(c[0] as String);
        for (var i = 0; i < expected.length; i++) {
          expect(p.perft(i + 1), expected[i]);
        }
      });
    }
  });

  group('rules', () {
    test("fool's mate is checkmate", () {
      final g = ChessGame();
      for (final s in ['f3', 'e5', 'g4', 'Qh4#']) {
        expect(g.playSan(s), isNotNull);
      }
      expect(g.result, GameResult.blackWins);
      expect(g.termination, Termination.checkmate);
    });
    test('stalemate', () {
      final g = ChessGame(fen: '7k/5Q2/6K1/8/8/8/8/8 b - - 0 1');
      expect(g.result, GameResult.draw);
      expect(g.termination, Termination.stalemate);
    });
    test('insufficient material', () {
      expect(ChessGame(fen: '8/8/4k3/8/8/3K4/8/8 w - - 0 1').termination, Termination.insufficientMaterial);
      expect(ChessGame(fen: '8/8/4k3/8/8/3KB3/8/8 w - - 0 1').termination, Termination.insufficientMaterial);
      expect(ChessGame(fen: '8/8/4k3/8/8/3KP3/8/8 w - - 0 1').termination, Termination.none);
    });
    test('castling both sides and illegal castling through check', () {
      final g = ChessGame(fen: 'r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1');
      expect(g.playSan('O-O'), isNotNull);
      expect(g.playSan('O-O-O'), isNotNull);
      final h = ChessGame(fen: 'r3k2r/8/8/8/8/5r2/8/R3K2R w KQkq - 0 1');
      expect(h.pos.moveFromSan('O-O'), isNull);
    });
    test('en passant', () {
      final g = ChessGame();
      for (final s in ['e4', 'a6', 'e5', 'd5']) {
        g.playSan(s);
      }
      final rec = g.playSan('exd6');
      expect(rec, isNotNull);
      expect(rec!.captured, isNot(0));
      expect(g.pos.b[squareFromName('d5')], 0);
    });
    test('promotion', () {
      final g = ChessGame(fen: '8/P6k/8/8/8/8/8/K7 w - - 0 1');
      expect(g.playUci('a7a8q'), isNotNull);
      expect(g.pos.b[squareFromName('a8')], makePiece(WHITE, QUEEN));
    });
    test('threefold repetition is claimable, fivefold is automatic', () {
      final g = ChessGame();
      final cycle = ['Nf3', 'Nf6', 'Ng1', 'Ng8'];
      for (var i = 0; i < 2; i++) {
        for (final s in cycle) {
          g.playSan(s);
        }
      }
      expect(g.canClaimThreefold, isTrue);
      for (var i = 0; i < 2; i++) {
        for (final s in cycle) {
          g.playSan(s);
        }
      }
      expect(g.termination, Termination.fivefoldRepetition);
    });
    test('fifty-move claim and seventy-five-move automatic draw', () {
      expect(ChessGame(fen: '4k3/8/8/8/8/8/8/R3K3 w - - 100 80').canClaimFiftyMove, isTrue);
      expect(ChessGame(fen: '4k3/8/8/8/8/8/8/R3K3 w - - 150 100').termination, Termination.seventyFiveMoveRule);
    });
    test('illegal moves are rejected and undo restores position', () {
      final g = ChessGame();
      expect(g.playUci('e2e5'), isNull);
      final before = g.fen;
      g.playSan('e4');
      g.undo();
      expect(g.fen, before);
    });
    test('PGN round trip', () {
      final g = ChessGame();
      for (final s in ['e4', 'e5', 'Nf3', 'Nc6', 'Bb5', 'a6']) {
        g.playSan(s);
      }
      final pgn = g.toPgn();
      final g2 = ChessGame.fromPgn(pgn);
      expect(g2.fen, g.fen);
      expect(g2.history.length, 6);
    });
    test('FEN round trip', () {
      const f = 'r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1';
      expect(Position.fromFen(f).fen(), f);
    });
  });
}
