import 'dart:math' as math;

import '../../../chess_engine/types.dart';
import 'mesh.dart';

class PieceModel {
  final Mesh body;
  final List<Mesh> extras; // depth-sorted separately (crown balls, merlons, head)
  final double height;
  final double radius;
  const PieceModel(this.body, this.extras, this.height, this.radius);
}

/// Procedurally generated Staunton-style piece geometry (no asset files needed,
/// zero texture memory). Models are cached per (type, quality).
class PieceModels {
  static final Map<int, PieceModel> _cache = {};

  static PieceModel get(int type, int segments) {
    final key = type * 100 + segments;
    return _cache.putIfAbsent(key, () => _build(type, segments));
  }

  static void clear() => _cache.clear();

  static double heightOf(int type) {
    switch (type) {
      case PAWN:
        return 0.9;
      case ROOK:
        return 1.15;
      case KNIGHT:
        return 1.3;
      case BISHOP:
        return 1.38;
      case QUEEN:
        return 1.62;
      default:
        return 1.82;
    }
  }

  // Common plinth used by every piece: (r, h)
  static List<List<double>> _plinth(double r) => [
        [0, 0],
        [r, 0],
        [r + 0.02, 0.03],
        [r + 0.02, 0.07, 1],
        [r - 0.02, 0.11],
        [r - 0.07, 0.14],
      ];

  static double _radiusAt(List<List<double>> p, double h) {
    for (var i = 0; i < p.length - 1; i++) {
      final a = p[i], b = p[i + 1];
      final lo = math.min(a[1], b[1]), hi = math.max(a[1], b[1]);
      if (h >= lo && h <= hi && hi - lo > 1e-9) {
        final u = (h - a[1]) / (b[1] - a[1]);
        return a[0] + (b[0] - a[0]) * u;
      }
    }
    return p.last[0];
  }

  /// Inserts decorative trim bands (h, half-height, bump) into a bottom-to-top
  /// profile so they are drawn in the right order with the body.
  static List<List<double>> _withBands(List<List<double>> prof, List<List<double>> bands) {
    var out = [for (final e in prof) List<double>.from(e)];
    for (final b in bands) {
      final h = b[0], t = b[1], bump = b[2];
      final before = out.where((e) => e[1] <= h - t + 1e-9).toList();
      final after = out.where((e) => e[1] >= h + t - 1e-9).toList();
      final mid = <List<double>>[
        [_radiusAt(out, h - t), h - t, 2],
        [_radiusAt(out, h - t * 0.4) + bump * 0.6, h - t * 0.4, 2],
        [_radiusAt(out, h) + bump, h, 2],
        [_radiusAt(out, h + t * 0.4) + bump * 0.6, h + t * 0.4, 2],
        [_radiusAt(out, h + t), h + t, 2],
      ];
      out = [...before, ...mid, ...after];
    }
    return out;
  }

  static PieceModel _build(int type, int seg) {
    final mb = MeshBuilder();
    final extras = <Mesh>[];
    final sph = math.max(8, seg ~/ 2 + 2);
    double height;
    double radius = 0.4;
    switch (type) {
      case PAWN:
        mb.lathe(_withBands([
          ..._plinth(0.33),
          [0.26, 0.17],
          [0.18, 0.24],
          [0.14, 0.36],
          [0.13, 0.46],
          [0.17, 0.49, 1],
          [0.19, 0.51],
          [0.12, 0.54, 1],
          [0.08, 0.56],
        ], [
          [0.30, 0.025, 0.025],
        ]), seg);
        mb.sphere(0, 0.69, 0, 0.17, sph);
        height = 0.9;
        radius = 0.33;
        break;
      case ROOK:
        mb.lathe(_withBands([
          ..._plinth(0.37),
          [0.30, 0.18],
          [0.25, 0.28],
          [0.22, 0.45],
          [0.22, 0.72],
          [0.31, 0.78, 1],
          [0.335, 0.84],
          [0.335, 0.93, 1],
          [0.0, 0.93],
        ], [
          [0.36, 0.03, 0.03],
        ]), seg);
        const merlons = 6;
        for (var i = 0; i < merlons; i++) {
          final a = 2 * math.pi * i / merlons;
          final m = MeshBuilder();
          m.box(0.285 * math.cos(a), 1.03, 0.285 * math.sin(a), 0.17, 0.2, 0.09, rotY: -a - math.pi / 2);
          extras.add(m.build());
        }
        height = 1.15;
        radius = 0.38;
        break;
      case KNIGHT:
        mb.lathe(_withBands([
          ..._plinth(0.37),
          [0.30, 0.18],
          [0.26, 0.26],
          [0.0, 0.30],
        ], [
          [0.215, 0.025, 0.025],
        ]), seg);
        final head = MeshBuilder();
        head.pillow(_knightOutline(), 0.17, slices: seg >= 24 ? 7 : 5);
        extras.add(head.build());
        height = 1.3;
        radius = 0.38;
        break;
      case BISHOP:
        mb.lathe(_withBands([
          ..._plinth(0.34),
          [0.27, 0.17],
          [0.19, 0.28],
          [0.14, 0.45],
          [0.12, 0.60],
          [0.19, 0.64, 1],
          [0.20, 0.67],
          [0.14, 0.70, 1],
          [0.19, 0.78],
          [0.215, 0.92],
          [0.19, 1.08],
          [0.12, 1.20],
          [0.04, 1.26],
          [0.0, 1.27],
        ], [
          [0.36, 0.025, 0.02],
          [1.02, 0.022, 0.02],
        ]), seg);
        mb.sphere(0, 1.31, 0, 0.055, sph, role: 1);
        height = 1.38;
        radius = 0.34;
        break;
      case QUEEN:
        mb.lathe(_withBands([
          ..._plinth(0.36),
          [0.29, 0.18],
          [0.21, 0.30],
          [0.15, 0.55],
          [0.13, 0.80],
          [0.19, 0.88, 1],
          [0.17, 0.95],
          [0.22, 1.12],
          [0.27, 1.30, 1],
          [0.26, 1.34],
          [0.20, 1.37],
          [0.0, 1.38],
        ], [
          [0.40, 0.03, 0.025],
          [0.72, 0.03, 0.025],
          [1.20, 0.025, 0.02],
        ]), seg);
        const crownBalls = 8;
        for (var i = 0; i < crownBalls; i++) {
          final a = 2 * math.pi * i / crownBalls;
          final m = MeshBuilder();
          m.sphere(0.235 * math.cos(a), 1.41, 0.235 * math.sin(a), 0.05, 8, role: 1);
          extras.add(m.build());
        }
        final top = MeshBuilder();
        top.sphere(0, 1.48, 0, 0.085, sph, role: 1);
        extras.add(top.build());
        height = 1.62;
        radius = 0.36;
        break;
      case KING:
      default:
        mb.lathe(_withBands([
          ..._plinth(0.37),
          [0.30, 0.18],
          [0.22, 0.30],
          [0.16, 0.55],
          [0.14, 0.85],
          [0.20, 0.93, 1],
          [0.18, 1.0],
          [0.24, 1.18],
          [0.28, 1.36, 1],
          [0.25, 1.42],
          [0.12, 1.46],
          [0.0, 1.47],
        ], [
          [0.42, 0.03, 0.025],
          [0.74, 0.03, 0.025],
          [1.26, 0.025, 0.02],
        ]), seg);
        final cross = MeshBuilder();
        cross.box(0, 1.66, 0, 0.075, 0.34, 0.075, role: 1);
        cross.box(0, 1.70, 0, 0.24, 0.075, 0.075, role: 1);
        extras.add(cross.build());
        height = 1.82;
        radius = 0.38;
        break;
    }
    return PieceModel(mb.build(), extras, height, radius);
  }

  /// Side-view horse head outline facing +X (units: square = 1).
  static List<List<double>> _knightOutline() => const [
        [-0.27, 0.28],
        [0.27, 0.28],
        [0.30, 0.45],
        [0.22, 0.60],
        [0.28, 0.68],
        [0.46, 0.66],
        [0.53, 0.76],
        [0.49, 0.90],
        [0.30, 1.12],
        [0.20, 1.16],
        [0.14, 1.30],
        [0.05, 1.18],
        [-0.08, 1.20],
        [-0.22, 1.02],
        [-0.30, 0.72],
        [-0.31, 0.45],
      ];
}
