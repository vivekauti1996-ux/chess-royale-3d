import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chess_royale_3d/chess_engine/position.dart';
import 'package:chess_royale_3d/data/models/settings.dart';
import 'package:chess_royale_3d/presentation/widgets/board/board_view.dart';

void main() {
  testWidgets('3D board renders and reports taps', (tester) async {
    final board = Position.start().b;
    int? tapped;
    await tester.pumpWidget(MaterialApp(
      home: SizedBox(
        width: 400,
        height: 520,
        child: BoardView(board: board, settings: const AppSettings(quality: 1), onSquareTap: (s) => tapped = s),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);
    await tester.tapAt(const Offset(200, 300));
    await tester.pump();
    expect(tapped, isNotNull);
  });

  testWidgets('2D fallback board renders', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: SizedBox(
        width: 400,
        height: 520,
        child: BoardView(board: Position.start().b, settings: const AppSettings(quality: 4)),
      ),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
