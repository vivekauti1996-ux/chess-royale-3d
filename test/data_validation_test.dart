import 'package:flutter_test/flutter_test.dart';
import 'package:chess_royale_3d/chess_engine/game.dart';
import 'package:chess_royale_3d/chess_engine/position.dart';
import 'package:chess_royale_3d/chess_engine/types.dart';
import 'package:chess_royale_3d/data/models/models.dart';
import 'package:chess_royale_3d/data/static/lesson_data.dart';
import 'package:chess_royale_3d/data/static/puzzle_data.dart';

void main() {
  group('puzzles', () {
    for (final p in kPuzzles) {
      test('${p.id} ${p.title}', () {
        final g = ChessGame(fen: p.fen);
        for (final u in p.solution) {
          expect(g.playUci(u), isNotNull, reason: 'illegal $u');
        }
        if (p.theme == PuzzleTheme.mateIn1) {
          expect(g.termination, Termination.checkmate);
        }
        if (p.theme == PuzzleTheme.mateIn2) {
          expect(g.termination, Termination.checkmate);
        }
        for (final a in p.alts) {
          expect(ChessGame(fen: p.fen).playUci(a), isNotNull, reason: 'alt $a');
        }
      });
    }
    test('ids are unique', () {
      expect(kPuzzles.map((e) => e.id).toSet().length, kPuzzles.length);
    });
  });

  group('lessons', () {
    for (final l in kLessons) {
      test(l.title, () {
        for (final s in l.steps) {
          final g = ChessGame(fen: s.fen);
          for (final u in s.demo) {
            expect(g.playUci(u), isNotNull, reason: '${s.title}: demo $u');
          }
          for (final t in s.task) {
            expect(Position.fromFen(s.fen).moveFromUci(t), isNotNull, reason: '${s.title}: task $t');
          }
        }
      });
    }
  });
}
