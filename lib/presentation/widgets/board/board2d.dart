import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../chess_engine/types.dart';
import '../../../data/models/settings.dart';
import 'board_themes.dart';

/// Lightweight flat board used when 3D is disabled or too slow for the device.
class Board2D extends StatelessWidget {
  final Uint8List board;
  final AppSettings settings;
  final bool flipped;
  final int selected;
  final List<int> targets;
  final int lastFrom, lastTo, checkSquare;
  final List<List<int>> arrows;
  final List<int> highlights;
  final ValueChanged<int>? onSquareTap;
  const Board2D({
    super.key,
    required this.board,
    required this.settings,
    required this.flipped,
    this.selected = -1,
    this.targets = const [],
    this.lastFrom = -1,
    this.lastTo = -1,
    this.checkSquare = -1,
    this.arrows = const [],
    this.highlights = const [],
    this.onSquareTap,
  });

  int _sqAt(Offset p, double side) {
    final cell = side / 8;
    final fd = (p.dx / cell).floor().clamp(0, 7).toInt();
    final rd = (p.dy / cell).floor().clamp(0, 7).toInt();
    if (flipped) return rd * 16 + (7 - fd);
    return (7 - rd) * 16 + fd;
  }

  @override
  Widget build(BuildContext context) {
    final theme = resolveBoardTheme(settings);
    return LayoutBuilder(builder: (context, c) {
      final side = c.biggest.shortestSide;
      return Center(
        child: SizedBox(
          width: side,
          height: side,
          child: GestureDetector(
            onTapUp: onSquareTap == null ? null : (d) => onSquareTap!(_sqAt(d.localPosition, side)),
            child: CustomPaint(
              painter: _Painter2D(this, theme),
              size: Size(side, side),
            ),
          ),
        ),
      );
    });
  }
}

class _Painter2D extends CustomPainter {
  final Board2D b;
  final BoardTheme theme;
  _Painter2D(this.b, this.theme);

  static const _glyph = {
    PAWN: '♟',
    KNIGHT: '♞',
    BISHOP: '♝',
    ROOK: '♜',
    QUEEN: '♛',
    KING: '♚',
  };

  Offset _center(int sq, double cell) {
    var f = sq & 7, r = 7 - (sq >> 4);
    if (b.flipped) {
      f = 7 - f;
      r = 7 - r;
    }
    return Offset((f + 0.5) * cell, (r + 0.5) * cell);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 8;
    final pt = kPieceThemes[b.settings.pieceTheme.clamp(0, kPieceThemes.length - 1).toInt()];
    for (var sq = 0; sq < 128; sq++) {
      if ((sq & 0x88) != 0) {
        sq += 7;
        continue;
      }
      final c = _center(sq, cell);
      final rect = Rect.fromCenter(center: c, width: cell, height: cell);
      final light = (((sq & 7) + (sq >> 4)) & 1) == 1;
      canvas.drawRect(rect, Paint()..color = light ? theme.lightA : theme.darkA);
      if (sq == b.lastFrom || sq == b.lastTo) {
        canvas.drawRect(rect, Paint()..color = const Color(0x66F2D99A));
      }
      if (b.highlights.contains(sq)) canvas.drawRect(rect, Paint()..color = const Color(0x6638E0A0));
      if (sq == b.selected) canvas.drawRect(rect, Paint()..color = const Color(0x99F2D99A));
      if (sq == b.checkSquare) {
        canvas.drawCircle(c, cell * 0.5, Paint()..color = const Color(0x88FF3030));
      }
    }
    for (var sq = 0; sq < 128; sq++) {
      if ((sq & 0x88) != 0) {
        sq += 7;
        continue;
      }
      final pc = b.board[sq];
      if (pc == 0) continue;
      final white = pieceColor(pc) == WHITE;
      final mat = white ? pt.white : pt.black;
      final c = _center(sq, cell);
      void draw(Color color, double dx, double dy, {bool stroke = false}) {
        final tp = TextPainter(
          text: TextSpan(
            text: _glyph[pieceType(pc)],
            style: stroke
                ? TextStyle(
                    fontSize: cell * 0.82,
                    foreground: Paint()
                      ..style = PaintingStyle.stroke
                      ..strokeWidth = cell * 0.04
                      ..color = color)
                : TextStyle(fontSize: cell * 0.82, color: color),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, c - Offset(tp.width / 2 - dx, tp.height / 2 - dy));
      }

      draw(const Color(0x55000000), cell * 0.03, cell * 0.04);
      draw(mat.base, 0, 0);
      draw(white ? mat.detail : mat.detail, 0, 0, stroke: true);
    }
    for (final t in b.targets) {
      final c = _center(t, cell);
      if (b.board[t] != 0) {
        canvas.drawCircle(
            c,
            cell * 0.44,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = cell * 0.07
              ..color = const Color(0xCCFF5A5A));
      } else {
        canvas.drawCircle(c, cell * 0.15, Paint()..color = const Color(0xCCF2D99A));
      }
    }
    for (final a in b.arrows) {
      final p0 = _center(a[0], cell), p1 = _center(a[1], cell);
      canvas.drawLine(
          p0,
          p1,
          Paint()
            ..strokeWidth = cell * 0.14
            ..strokeCap = StrokeCap.round
            ..color = const Color(0xCC38E0A0));
    }
  }

  @override
  bool shouldRepaint(covariant _Painter2D old) => true;
}
