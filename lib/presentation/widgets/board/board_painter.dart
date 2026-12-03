import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../chess_engine/types.dart';
import 'board_themes.dart';
import 'camera.dart';
import 'mesh.dart';
import 'piece_models.dart';

/// One piece to render this frame.
class PieceInst {
  final int type;
  final int color;
  final double x, z;
  double lift;
  double scale;
  double tilt; // radians, rotation about the Z axis (toppling)
  double alpha;
  final int square; // 0x88 square it logically occupies (hit testing), -1 for ghosts
  PieceInst(this.type, this.color, this.x, this.z,
      {this.lift = 0, this.scale = 1, this.tilt = 0, this.alpha = 1, this.square = -1});
}

class Particle {
  double x, y, z, vx, vy, vz, life, maxLife, size;
  Color color;
  Particle(this.x, this.y, this.z, this.vx, this.vy, this.vz, this.life, this.size, this.color)
      : maxLife = life;
}

class ArrowSpec {
  final int from, to;
  final Color color;
  const ArrowSpec(this.from, this.to, this.color);
}

/// Mutable per-frame scene description, owned by the BoardView state.
class BoardScene {
  double yaw = 0, pitch = 0.95, zoom = 1.0;
  double time = 0;
  BoardTheme theme = kBoardThemes[0];
  PieceTheme pieceTheme = kPieceThemes[0];
  int quality = 1; // 1 high, 2 medium, 3 low
  bool reflections = true;
  bool coordinates = true;
  List<PieceInst> pieces = [];
  List<Particle> particles = [];
  Set<int> legalTargets = {};
  Set<int> captureTargets = {};
  int selected = -1;
  int lastFrom = -1, lastTo = -1;
  int checkSquare = -1;
  Set<int> highlights = {};
  List<ArrowSpec> arrows = [];
  double selectPulse = 0;

  int get segments => quality == 1 ? 28 : (quality == 2 ? 18 : 12);
}

class BoardPainter extends CustomPainter {
  final BoardScene scene;
  BoardPainter(this.scene, Listenable repaint) : super(repaint: repaint);

  static const double half = 4.0; // playing surface half width
  static const double frameW = 0.55;
  static const double thickness = 0.55;

  // Light in view space (up-left-front) and half vector with view (0,0,1).
  static const double _lx = -0.42, _ly = 0.74, _lz = 0.52;
  static final double _hx = _lx, _hy = _ly, _hz = _lz + 1.0;
  static final double _hLen = math.sqrt(_hx * _hx + _hy * _hy + _hz * _hz);

  static final Map<String, TextPainter> _labelCache = {};

  @override
  bool shouldRepaint(covariant BoardPainter oldDelegate) => true;

  @override
  void paint(Canvas canvas, Size size) {
    final s = scene;
    final cam = BoardCamera(size, s.yaw, s.pitch, s.zoom);
    final theme = s.theme;

    _drawTableShadow(canvas, cam);
    _drawBoardBody(canvas, cam, theme);
    _drawFrame(canvas, cam, theme);
    _drawSquares(canvas, cam, theme);
    if (s.coordinates) _drawLabels(canvas, cam, theme);
    _drawSheen(canvas, cam, theme);
    _drawHighlights(canvas, cam);
    _drawArrows(canvas, cam);
    _drawShadows(canvas, cam);

    final sorted = List<PieceInst>.from(s.pieces)
      ..sort((a, b) => cam.depthOf(b.x, 0, b.z).compareTo(cam.depthOf(a.x, 0, a.z)));

    if (s.reflections && s.quality == 1) {
      canvas.save();
      canvas.clipPath(_boardPath(cam, -half, half, 0));
      canvas.saveLayer(null, Paint()..color = const Color(0x40000000));
      for (final p in sorted) {
        if (p.alpha < 0.99) continue;
        _drawPiece(canvas, cam, p, mirror: true);
      }
      canvas.restore();
      canvas.restore();
    }

    for (final p in sorted) {
      if (p.alpha < 0.99) {
        final c = cam.project(p.x, 0.7, p.z);
        final r = cam.scaleAt(p.x, 0.7, p.z) * 1.6;
        canvas.saveLayer(Rect.fromCenter(center: c, width: r * 2.4, height: r * 3.2),
            Paint()..color = Color.fromRGBO(0, 0, 0, p.alpha.clamp(0.0, 1.0).toDouble()));
        _drawPiece(canvas, cam, p);
        canvas.restore();
      } else {
        _drawPiece(canvas, cam, p);
      }
    }
    _drawParticles(canvas, cam);
  }

  // ---------------------------------------------------------------- board

  Path _boardPath(BoardCamera cam, double a, double b, double y) {
    final path = Path();
    final p0 = cam.project(a, y, a);
    final p1 = cam.project(b, y, a);
    final p2 = cam.project(b, y, b);
    final p3 = cam.project(a, y, b);
    path.moveTo(p0.dx, p0.dy);
    path.lineTo(p1.dx, p1.dy);
    path.lineTo(p2.dx, p2.dy);
    path.lineTo(p3.dx, p3.dy);
    path.close();
    return path;
  }

  Path _quad(BoardCamera cam, List<List<double>> pts) {
    final path = Path();
    for (var i = 0; i < pts.length; i++) {
      final o = cam.project(pts[i][0], pts[i][1], pts[i][2]);
      if (i == 0) {
        path.moveTo(o.dx, o.dy);
      } else {
        path.lineTo(o.dx, o.dy);
      }
    }
    path.close();
    return path;
  }

  void _drawTableShadow(Canvas canvas, BoardCamera cam) {
    final e = half + frameW;
    final path = _quad(cam, [
      [-e - 0.3, -thickness, -e - 0.3],
      [e + 0.3, -thickness, -e - 0.3],
      [e + 0.3, -thickness, e + 0.3],
      [-e - 0.3, -thickness, e + 0.3],
    ]);
    canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0x99000000)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 18 * cam.zoom));
  }

  void _drawBoardBody(Canvas canvas, BoardCamera cam, BoardTheme theme) {
    final e = half + frameW;
    // four side faces, drawn only when facing the camera
    final faces = <List<List<double>>>[
      [[-e, 0, e], [e, 0, e], [e, -thickness, e], [-e, -thickness, e]], // +z
      [[e, 0, -e], [-e, 0, -e], [-e, -thickness, -e], [e, -thickness, -e]], // -z
      [[e, 0, e], [e, 0, -e], [e, -thickness, -e], [e, -thickness, e]], // +x
      [[-e, 0, -e], [-e, 0, e], [-e, -thickness, e], [-e, -thickness, -e]], // -x
    ];
    final normals = [
      [0.0, 0.0, 1.0],
      [0.0, 0.0, -1.0],
      [1.0, 0.0, 0.0],
      [-1.0, 0.0, 0.0]
    ];
    for (var i = 0; i < 4; i++) {
      final n = normals[i];
      final v = cam.toView(n[0], 0, n[2]);
      final base = cam.toView(0, 0, 0);
      // Facing test: view-space normal z component (relative to origin) > 0.
      final nz = v[2] - base[2];
      if (nz <= 0.02) continue;
      final path = _quad(cam, faces[i]);
      final shade = 0.55 + 0.45 * nz;
      final top = cam.project(faces[i][0][0], 0, faces[i][0][2]);
      final bottom = cam.project(faces[i][3][0], -thickness, faces[i][3][2]);
      canvas.drawPath(
          path,
          Paint()
            ..shader = ui.Gradient.linear(top, bottom, [
              _mul(theme.frameA, shade),
              _mul(theme.frameB, shade * 0.85),
            ]));
      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = const Color(0x55FFFFFF));
    }
  }

  void _drawFrame(Canvas canvas, BoardCamera cam, BoardTheme theme) {
    final e = half + frameW;
    final outer = _boardPath(cam, -e, e, 0);
    final inner = _boardPath(cam, -half, half, 0);
    final ring = Path.combine(PathOperation.difference, outer, inner);
    final a = cam.project(-e, 0, -e);
    final b = cam.project(e, 0, e);
    canvas.drawPath(
        ring,
        Paint()
          ..shader = ui.Gradient.linear(a, b, [theme.frameA, theme.frameB, theme.frameA], [0, 0.55, 1]));
    // inlay line and bevel highlights
    final inlay = _boardPath(cam, -half - 0.12, half + 0.12, 0.002);
    canvas.drawPath(
        inlay,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, cam.scaleAt(0, 0, 0) * 0.05)
          ..color = theme.frameInlay.withAlpha(200));
    canvas.drawPath(
        outer,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0x88FFFFFF));
    if (theme.neonEdge != null) {
      canvas.drawPath(
          inner,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = theme.neonEdge!.withAlpha(200)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    }
  }

  static double _hash(int a, int b) {
    var h = (a * 374761393 + b * 668265263) & 0x7fffffff;
    h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff;
    return (h & 0xffff) / 65535.0;
  }

  void _drawSquares(Canvas canvas, BoardCamera cam, BoardTheme theme) {
    final veins = scene.quality <= 2;
    final veinPaint = Paint()
      ..style = PaintingStyle.stroke
      ..color = theme.vein.withAlpha((theme.veinOpacity * 255).round());
    final neon = theme.neonEdge;
    for (var r = 0; r < 8; r++) {
      for (var f = 0; f < 8; f++) {
        final isLight = ((f + r) & 1) == 1;
        final x0 = f - 4.0, z0 = 3.0 - r;
        final x1 = x0 + 1, z1 = z0 + 1;
        final path = _quad(cam, [
          [x0, 0, z0],
          [x1, 0, z0],
          [x1, 0, z1],
          [x0, 0, z1],
        ]);
        final n = _hash(f, r);
        final ca = isLight ? theme.lightA : theme.darkA;
        final cb = isLight ? theme.lightB : theme.darkB;
        final c0 = cam.project(x0, 0, z1);
        final c1 = cam.project(x1, 0, z0);
        final shift = 0.15 * (n - 0.5);
        canvas.drawPath(
            path,
            Paint()
              ..shader = ui.Gradient.linear(c0, c1, [
                Color.lerp(ca, cb, (0.1 + shift).clamp(0.0, 1.0).toDouble())!,
                Color.lerp(ca, cb, (0.9 + shift).clamp(0.0, 1.0).toDouble())!,
              ]));
        if (veins) {
          final sc = cam.scaleAt(x0 + .5, 0, z0 + .5);
          veinPaint.strokeWidth = math.max(0.6, sc * 0.018);
          final nv = scene.quality == 1 ? 2 : 1;
          for (var k = 0; k < nv; k++) {
            final h1 = _hash(f * 7 + k, r * 13 + 3);
            final h2 = _hash(f * 11 + k * 5, r * 3 + 9);
            final h3 = _hash(f * 5 + 1, r * 17 + k);
            final p0 = cam.project(x0 + h1, 0, z0);
            final pm = cam.project(x0 + h2, 0, z0 + 0.5 + (h3 - 0.5) * 0.4);
            final p1 = cam.project(x0 + (1 - h1) * 0.8 + 0.1, 0, z1);
            final vp = Path()
              ..moveTo(p0.dx, p0.dy)
              ..quadraticBezierTo(pm.dx, pm.dy, p1.dx, p1.dy);
            canvas.drawPath(vp, veinPaint);
          }
        }
        if (neon != null) {
          canvas.drawPath(
              path,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1
                ..color = neon.withAlpha(isLight ? 110 : 70));
        }
      }
    }
    if (theme.glass) {
      canvas.drawPath(
          _boardPath(cam, -half, half, 0),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = const Color(0xAAFFFFFF));
    }
  }

  void _drawLabels(Canvas canvas, BoardCamera cam, BoardTheme theme) {
    const files = 'abcdefgh';
    final off = half + frameW / 2;
    for (var i = 0; i < 8; i++) {
      final x = i - 3.5;
      final z = 3.5 - i;
      _label(canvas, cam, files[i], x, off, theme.labelColor);
      _label(canvas, cam, files[i], x, -off, theme.labelColor);
      _label(canvas, cam, (i + 1).toString(), -off, z, theme.labelColor);
      _label(canvas, cam, (i + 1).toString(), off, z, theme.labelColor);
    }
  }

  void _label(Canvas canvas, BoardCamera cam, String text, double x, double z, Color color) {
    final c = cam.project(x, 0.003, z);
    final px = (cam.scaleAt(x, 0, z) * 0.3).clamp(7.0, 22.0).toDouble().roundToDouble();
    final key = '$text|$px|${color.value}';
    final tp = _labelCache.putIfAbsent(key, () {
      final t = TextPainter(
        text: TextSpan(text: text, style: TextStyle(color: color.withAlpha(230), fontSize: px, fontWeight: FontWeight.w700)),
        textDirection: TextDirection.ltr,
      )..layout();
      return t;
    });
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  void _drawSheen(Canvas canvas, BoardCamera cam, BoardTheme theme) {
    final a = cam.project(-half, 0, half);
    final b = cam.project(half, 0, -half);
    canvas.drawPath(
        _boardPath(cam, -half, half, 0),
        Paint()
          ..shader = ui.Gradient.linear(a, b, [
            const Color(0x00FFFFFF),
            Color.fromARGB(theme.glass ? 70 : 38, 255, 255, 255),
            const Color(0x00FFFFFF),
          ], [0.25, 0.5, 0.75]));
  }

  // ----------------------------------------------------------- highlights

  Path _groundCircle(BoardCamera cam, double x, double z, double radius, {int n = 22}) {
    final path = Path();
    for (var i = 0; i < n; i++) {
      final a = 2 * math.pi * i / n;
      final o = cam.project(x + radius * math.cos(a), 0.004, z + radius * math.sin(a));
      if (i == 0) {
        path.moveTo(o.dx, o.dy);
      } else {
        path.lineTo(o.dx, o.dy);
      }
    }
    path.close();
    return path;
  }

  static double _sqX(int sq) => (sq & 7) - 3.5;
  static double _sqZ(int sq) => 3.5 - (sq >> 4);

  void _fillSquare(Canvas canvas, BoardCamera cam, int sq, Color color) {
    final x = _sqX(sq), z = _sqZ(sq);
    canvas.drawPath(
        _quad(cam, [
          [x - .5, 0.003, z - .5],
          [x + .5, 0.003, z - .5],
          [x + .5, 0.003, z + .5],
          [x - .5, 0.003, z + .5],
        ]),
        Paint()..color = color);
  }

  void _drawHighlights(Canvas canvas, BoardCamera cam) {
    final s = scene;
    final pulse = 0.5 + 0.5 * math.sin(s.time * 4.0);
    for (final h in s.highlights) {
      _fillSquare(canvas, cam, h, const Color(0x6638E0A0));
    }
    if (s.lastFrom >= 0) _fillSquare(canvas, cam, s.lastFrom, const Color(0x55F2D99A));
    if (s.lastTo >= 0) _fillSquare(canvas, cam, s.lastTo, const Color(0x77F2D99A));
    if (s.selected >= 0) {
      _fillSquare(canvas, cam, s.selected, const Color(0x88F2D99A));
      canvas.drawPath(
          _groundCircle(cam, _sqX(s.selected), _sqZ(s.selected), 0.44),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..color = Color.fromARGB((150 + 90 * pulse).round(), 255, 224, 140)
            ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 2));
    }
    if (s.checkSquare >= 0) {
      final x = _sqX(s.checkSquare), z = _sqZ(s.checkSquare);
      final k = 1.0 + 0.12 * math.sin(s.time * 5.0);
      for (final e in const [[1.0, 0.16], [0.75, 0.2], [0.5, 0.3]]) {
        canvas.drawPath(
            _groundCircle(cam, x, z, e[0] * k),
            Paint()
              ..color = Color.fromRGBO(255, 40, 40, e[1])
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
      }
    }
    for (final t in s.legalTargets) {
      final x = _sqX(t), z = _sqZ(t);
      if (s.captureTargets.contains(t)) {
        canvas.drawPath(
            _groundCircle(cam, x, z, 0.44),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = math.max(2.0, cam.scaleAt(x, 0, z) * 0.07)
              ..color = Color.fromARGB((170 + 70 * pulse).round(), 255, 90, 90));
      } else {
        canvas.drawPath(
            _groundCircle(cam, x, z, 0.16 + 0.02 * pulse),
            Paint()..color = Color.fromARGB((170 + 60 * pulse).round(), 242, 217, 154));
      }
    }
  }

  void _drawArrows(Canvas canvas, BoardCamera cam) {
    for (final a in scene.arrows) {
      final x0 = _sqX(a.from), z0 = _sqZ(a.from), x1 = _sqX(a.to), z1 = _sqZ(a.to);
      final dx = x1 - x0, dz = z1 - z0;
      final len = math.sqrt(dx * dx + dz * dz);
      if (len < 0.01) continue;
      final ux = dx / len, uz = dz / len;
      final px = -uz, pz = ux;
      const sw = 0.09, hw = 0.26, hl = 0.38;
      final bx = x1 - ux * hl, bz = z1 - uz * hl;
      final pts = [
        [x0 + ux * 0.25 + px * sw, 0.012, z0 + uz * 0.25 + pz * sw],
        [bx + px * sw, 0.012, bz + pz * sw],
        [bx + px * hw, 0.012, bz + pz * hw],
        [x1 - ux * 0.08, 0.012, z1 - uz * 0.08],
        [bx - px * hw, 0.012, bz - pz * hw],
        [bx - px * sw, 0.012, bz - pz * sw],
        [x0 + ux * 0.25 - px * sw, 0.012, z0 + uz * 0.25 - pz * sw],
      ];
      final path = _quad(cam, pts);
      canvas.drawPath(path, Paint()..color = a.color.withAlpha(215));
      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = const Color(0x99FFFFFF));
    }
  }

  void _drawShadows(Canvas canvas, BoardCamera cam) {
    final off = cam.viewDirToWorldXZ(0.14, 0, -0.10);
    final path = Path();
    for (final p in scene.pieces) {
      if (p.alpha < 0.3) continue;
      final lift = p.lift.clamp(0.0, 1.0).toDouble();
      final rad = (0.34 + 0.05 * lift) * p.scale;
      final c = _groundCircle(cam, p.x + off[0] * (1 + lift), p.z + off[1] * (1 + lift), rad, n: 14);
      path.addPath(c, Offset.zero);
    }
    final blur = scene.quality == 3 ? 0.0 : math.max(2.0, cam.scaleAt(0, 0, 0) * 0.16);
    canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0x66000000)
          ..maskFilter = blur > 0 ? MaskFilter.blur(BlurStyle.normal, blur) : null);
  }

  // --------------------------------------------------------------- pieces

  static Color _mul(Color c, double k) => Color.fromARGB(
      255,
      (c.red * k).round().clamp(0, 255).toInt(),
      (c.green * k).round().clamp(0, 255).toInt(),
      (c.blue * k).round().clamp(0, 255).toInt());

  void _drawPiece(Canvas canvas, BoardCamera cam, PieceInst p, {bool mirror = false}) {
    final model = PieceModels.get(p.type, scene.segments);
    final mat = p.color == WHITE ? scene.pieceTheme.white : scene.pieceTheme.black;

    // World rotation: yaw (knight facing) then tilt about Z.
    final psi = p.type == KNIGHT ? (p.color == WHITE ? 0.35 : math.pi + 0.35) : 0.0;
    final cp = math.cos(psi), sp = math.sin(psi);
    final ct = math.cos(p.tilt), st = math.sin(p.tilt);
    // Rows of Rw (world = Rw * local)
    final w00 = ct * cp, w01 = -st, w02 = ct * sp;
    var w10 = st * cp, w11 = ct, w12 = st * sp;
    final w20 = -sp, w21 = 0.0, w22 = cp;
    var ty = p.lift;
    if (mirror) {
      w10 = -w10;
      w11 = -w11;
      w12 = -w12;
      ty = -ty;
    }
    // M = Rv * Rw
    final m00 = cam.r00 * w00 + cam.r01 * w10 + cam.r02 * w20;
    final m01 = cam.r00 * w01 + cam.r01 * w11 + cam.r02 * w21;
    final m02 = cam.r00 * w02 + cam.r01 * w12 + cam.r02 * w22;
    final m10 = cam.r10 * w00 + cam.r11 * w10 + cam.r12 * w20;
    final m11 = cam.r10 * w01 + cam.r11 * w11 + cam.r12 * w21;
    final m12 = cam.r10 * w02 + cam.r11 * w12 + cam.r12 * w22;
    final m20 = cam.r20 * w00 + cam.r21 * w10 + cam.r22 * w20;
    final m21 = cam.r20 * w01 + cam.r21 * w11 + cam.r22 * w21;
    final m22 = cam.r20 * w02 + cam.r21 * w12 + cam.r22 * w22;
    final t = cam.toView(p.x, ty, p.z);

    final xf = _Xf(m00, m01, m02, m10, m11, m12, m20, m21, m22, t[0], t[1], t[2], p.scale);
    _drawMesh(canvas, cam, model.body, xf, mat, mirror);
    if (model.extras.isNotEmpty) {
      final order = <List<Object>>[];
      for (final e in model.extras) {
        final vz = m20 * e.cx * p.scale + m21 * e.cy * p.scale + m22 * e.cz * p.scale + t[2];
        order.add([vz, e]);
      }
      order.sort((a, b) => (a[0] as double).compareTo(b[0] as double));
      for (final o in order) {
        _drawMesh(canvas, cam, o[1] as Mesh, xf, mat, mirror);
      }
    }
  }

  void _drawMesh(Canvas canvas, BoardCamera cam, Mesh m, _Xf x, PieceMaterial mat, bool mirror) {
    final nv = m.vertexCount;
    final pos = Float32List(nv * 2);
    final col = Int32List(nv);
    final P = m.pos, N = m.nor, R = m.role;
    final f = cam.f, cx = cam.cx, cy = cam.cy;

    final bR = mat.base.red.toDouble(), bG = mat.base.green.toDouble(), bB = mat.base.blue.toDouble();
    final dR = mat.detail.red.toDouble(), dG = mat.detail.green.toDouble(), dB = mat.detail.blue.toDouble();
    final sR = mat.specColor.red.toDouble(), sG = mat.specColor.green.toDouble(), sB = mat.specColor.blue.toDouble();
    final rimC = mat.rim;
    final rR = rimC?.red.toDouble() ?? 0, rG = rimC?.green.toDouble() ?? 0, rB = rimC?.blue.toDouble() ?? 0;
    final alpha = (mat.alpha * 255).round();
    final dim = mirror ? 0.75 : 1.0;
    final hx = _hx / _hLen, hy = _hy / _hLen, hz = _hz / _hLen;

    for (var i = 0; i < nv; i++) {
      final lx = P[i * 3] * x.s, ly = P[i * 3 + 1] * x.s, lz = P[i * 3 + 2] * x.s;
      final vx = x.m00 * lx + x.m01 * ly + x.m02 * lz + x.tx;
      final vy = x.m10 * lx + x.m11 * ly + x.m12 * lz + x.ty;
      final vz = x.m20 * lx + x.m21 * ly + x.m22 * lz + x.tz;
      final k = f / (BoardCamera.camDist - vz);
      pos[i * 2] = cx + vx * k;
      pos[i * 2 + 1] = cy - vy * k;

      final nx0 = N[i * 3], ny0 = N[i * 3 + 1], nz0 = N[i * 3 + 2];
      final nx = x.m00 * nx0 + x.m01 * ny0 + x.m02 * nz0;
      final ny = x.m10 * nx0 + x.m11 * ny0 + x.m12 * nz0;
      final nz = x.m20 * nx0 + x.m21 * ny0 + x.m22 * nz0;
      final ndl = nx * _lx + ny * _ly + nz * _lz;
      final ndh = nx * hx + ny * hy + nz * hz;
      final diff = ndl > 0 ? ndl * mat.diffuse : 0.0;
      final amb = mat.ambient + 0.14 * ny;
      final spec = ndh > 0 ? math.pow(ndh, mat.shininess) * mat.specular : 0.0;
      final sky = ny > 0 ? ny * ny * 0.10 * mat.specular * 255 : 0.0;
      var rim = 0.0;
      if (rimC != null) {
        final e = 1.0 - (nz > 0 ? nz : 0.0);
        rim = e * e * e * mat.rimStrength;
      }
      final lit = (amb + diff).clamp(0.12, 1.4).toDouble();
      final isDetail = R[i] == 1;
      final br = isDetail ? dR : bR, bg = isDetail ? dG : bG, bb = isDetail ? dB : bB;
      final detailSpec = isDetail ? 1.25 : 1.0;
      var r = (br * lit + (sR * spec * detailSpec) + sky + rR * rim) * dim;
      var g = (bg * lit + (sG * spec * detailSpec) + sky + rG * rim) * dim;
      var b = (bb * lit + (sB * spec * detailSpec) + sky + rB * rim) * dim;
      if (r > 255) r = 255;
      if (g > 255) g = 255;
      if (b > 255) b = 255;
      col[i] = (alpha << 24) | (r.toInt() << 16) | (g.toInt() << 8) | b.toInt();
    }

    // Back-face culling in screen space (front faces have negative signed area).
    final idx = m.idx;
    final out = Uint16List(idx.length);
    var cnt = 0;
    for (var t = 0; t < idx.length; t += 3) {
      final a = idx[t], b = idx[t + 1], c = idx[t + 2];
      final ax = pos[a * 2], ay = pos[a * 2 + 1];
      final cross = (pos[b * 2] - ax) * (pos[c * 2 + 1] - ay) - (pos[c * 2] - ax) * (pos[b * 2 + 1] - ay);
      final front = mirror ? cross > 0 : cross < 0;
      if (front) {
        out[cnt++] = a;
        out[cnt++] = b;
        out[cnt++] = c;
      }
    }
    if (cnt == 0) return;
    final vertices = ui.Vertices.raw(
      ui.VertexMode.triangles,
      pos,
      colors: col,
      indices: Uint16List.sublistView(out, 0, cnt),
    );
    canvas.drawVertices(vertices, BlendMode.srcOver, Paint());
  }

  void _drawParticles(Canvas canvas, BoardCamera cam) {
    if (scene.particles.isEmpty) return;
    final paint = Paint()..blendMode = BlendMode.plus;
    for (final p in scene.particles) {
      final o = cam.project(p.x, p.y, p.z);
      final k = (p.life / p.maxLife).clamp(0.0, 1.0).toDouble();
      final r = math.max(1.2, cam.scaleAt(p.x, p.y, p.z) * p.size * (0.4 + 0.6 * k));
      paint.color = p.color.withAlpha((255 * k).round());
      canvas.drawCircle(o, r, paint);
    }
  }
}

class _Xf {
  final double m00, m01, m02, m10, m11, m12, m20, m21, m22, tx, ty, tz, s;
  const _Xf(this.m00, this.m01, this.m02, this.m10, this.m11, this.m12, this.m20, this.m21, this.m22,
      this.tx, this.ty, this.tz, this.s);
}
