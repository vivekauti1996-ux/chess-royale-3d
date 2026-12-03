import 'package:flutter_test/flutter_test.dart';
import 'package:chess_royale_3d/ai/builtin_search.dart';
import 'package:chess_royale_3d/ai/analysis.dart';
import 'package:chess_royale_3d/ai/openings.dart';
import 'package:chess_royale_3d/chess_engine/game.dart';
import 'package:chess_royale_3d/chess_engine/position.dart';

void main() {
  test('built-in engine finds mate in one', () {
    final p = Position.fromFen('6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 1');
    final r = searchBest(p, maxDepth: 3, timeMs: 2000);
    expect(p.uci(r.move), 'a1a8');
  });

  test('built-in engine captures a hanging queen', () {
    final p = Position.fromFen('7k/8/8/3q4/8/8/8/K2R4 w - - 0 1');
    final r = searchBest(p, maxDepth: 3, timeMs: 2000);
    expect(p.uci(r.move), 'd1d5');
  });

  test('searchEntry returns a legal move from the start position', () {
    final r = searchEntry({'fen': startFenForTest, 'depth': 2, 'time': 500, 'margin': 0, 'seed': 1});
    expect(Position.start().moveFromUci(r['uci'] as String), isNotNull);
  });

  test('opening book names and suggests moves', () {
    expect(OpeningBook.identify(['e4', 'e5', 'Nf3', 'Nc6', 'Bb5'])!.name, 'Ruy Lopez');
    expect(OpeningBook.suggest(['e4', 'e5', 'Nf3', 'Nc6']), isNotNull);
    // every book line must be legal
    for (final o in kOpenings) {
      final g = ChessGame();
      for (final s in o.san) {
        expect(g.playSan(s), isNotNull, reason: '${o.name}: $s');
      }
    }
  });

  test('threat detection flags an undefended attacked piece', () {
    final p = Position.fromFen('4k3/8/8/3n4/8/2B5/8/4K3 w - - 0 1');
    // white bishop c3 is attacked by the knight on d5 and has no defender
    expect(detectThreats(p, 0).length, 1);
    final q = Position.fromFen('4k3/8/8/8/1b6/2N5/8/4K3 w - - 0 1');
    expect(detectThreats(q, 0).length, 1); // knight c3 attacked by bishop b4, undefended
  });
}

const String startFenForTest = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';
