import 'dart:math' as math;
import 'dart:typed_data';

/// Triangle mesh with per-vertex normals and a material role
/// (0 = body colour, 1 = detail colour).
class Mesh {
  final Float32List pos;
  final Float32List nor;
  final Uint16List idx;
  final Uint8List role;
  final double cx, cy, cz;
  Mesh(this.pos, this.nor, this.idx, this.role, this.cx, this.cy, this.cz);
  int get vertexCount => pos.length ~/ 3;
}

class MeshBuilder {
  final List<double> _p = [];
  final List<double> _n = [];
  final List<int> _r = [];
  final List<int> _i = [];

  int get vertexCount => _p.length ~/ 3;
  int get triCount => _i.length ~/ 3;

  int addVertex(double x, double y, double z, double nx, double ny, double nz, int role) {
    _p..add(x)..add(y)..add(z);
    _n..add(nx)..add(ny)..add(nz);
    _r.add(role);
    return _p.length ~/ 3 - 1;
  }

  void addTri(int a, int b, int c) {
    _i..add(a)..add(b)..add(c);
  }

  /// Smooth normals accumulated from face normals for vertices >= [vStart]
  /// using triangles >= [tStart]. Triangles must be wound consistently (CCW outside).
  void computeNormals(int vStart, int tStart) {
    for (var v = vStart; v < vertexCount; v++) {
      _n[v * 3] = 0;
      _n[v * 3 + 1] = 0;
      _n[v * 3 + 2] = 0;
    }
    for (var t = tStart; t < triCount; t++) {
      final a = _i[t * 3], b = _i[t * 3 + 1], c = _i[t * 3 + 2];
      final ax = _p[a * 3], ay = _p[a * 3 + 1], az = _p[a * 3 + 2];
      final ux = _p[b * 3] - ax, uy = _p[b * 3 + 1] - ay, uz = _p[b * 3 + 2] - az;
      final vx = _p[c * 3] - ax, vy = _p[c * 3 + 1] - ay, vz = _p[c * 3 + 2] - az;
      final nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
      for (final k in [a, b, c]) {
        _n[k * 3] += nx;
        _n[k * 3 + 1] += ny;
        _n[k * 3 + 2] += nz;
      }
    }
    for (var v = vStart; v < vertexCount; v++) {
      final x = _n[v * 3], y = _n[v * 3 + 1], z = _n[v * 3 + 2];
      final l = math.sqrt(x * x + y * y + z * z);
      if (l > 1e-9) {
        _n[v * 3] = x / l;
        _n[v * 3 + 1] = y / l;
        _n[v * 3 + 2] = z / l;
      } else {
        _n[v * 3 + 1] = 1;
      }
    }
  }

  /// Finalises the mesh. Triangle winding is corrected so that the geometric
  /// normal agrees with the vertex normals (outside = counter-clockwise).
  Mesh build() {
    final idx = <int>[];
    for (var t = 0; t < _i.length; t += 3) {
      final a = _i[t], b = _i[t + 1], c = _i[t + 2];
      final ax = _p[a * 3], ay = _p[a * 3 + 1], az = _p[a * 3 + 2];
      final ux = _p[b * 3] - ax, uy = _p[b * 3 + 1] - ay, uz = _p[b * 3 + 2] - az;
      final vx = _p[c * 3] - ax, vy = _p[c * 3 + 1] - ay, vz = _p[c * 3 + 2] - az;
      final nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
      final avx = _n[a * 3] + _n[b * 3] + _n[c * 3];
      final avy = _n[a * 3 + 1] + _n[b * 3 + 1] + _n[c * 3 + 1];
      final avz = _n[a * 3 + 2] + _n[b * 3 + 2] + _n[c * 3 + 2];
      final d = nx * avx + ny * avy + nz * avz;
      if (d >= 0) {
        idx..add(a)..add(b)..add(c);
      } else {
        idx..add(a)..add(c)..add(b);
      }
    }
    var sx = 0.0, sy = 0.0, sz = 0.0;
    final nv = vertexCount;
    for (var v = 0; v < nv; v++) {
      sx += _p[v * 3];
      sy += _p[v * 3 + 1];
      sz += _p[v * 3 + 2];
    }
    return Mesh(
      Float32List.fromList(_p),
      Float32List.fromList(_n),
      Uint16List.fromList(idx),
      Uint8List.fromList(_r),
      nv == 0 ? 0 : sx / nv,
      nv == 0 ? 0 : sy / nv,
      nv == 0 ? 0 : sz / nv,
    );
  }

  /// Surface of revolution around the Y axis. [profile] items are (r, h) or
  /// (r, h, flags) where flags bit 0 marks a sharp crease and bit 1 marks the
  /// ring as "detail" material (gold / silver trim).
  void lathe(List<List<double>> profile, int segments,
      {int role = 0, double ox = 0, double oy = 0, double oz = 0}) {
    final n = profile.length;
    if (n < 2) return;
    final segN = <List<double>>[]; // (nr, nh) per segment
    for (var k = 0; k < n - 1; k++) {
      final dr = profile[k + 1][0] - profile[k][0];
      final dh = profile[k + 1][1] - profile[k][1];
      final len = math.sqrt(dr * dr + dh * dh);
      if (len < 1e-9) {
        segN.add(k > 0 ? segN[k - 1] : [1.0, 0.0]);
      } else {
        segN.add([dh / len, -dr / len]);
      }
    }
    final ringsOut = <int>[]; // ring used as the END of segment k-1 (point k)
    final ringsIn = <int>[]; // ring used as the START of segment k (point k)
    final cs = List<double>.generate(segments, (j) => math.cos(2 * math.pi * j / segments));
    final sn = List<double>.generate(segments, (j) => math.sin(2 * math.pi * j / segments));
    int makeRing(int k, double nr, double nh) {
      final start = vertexCount;
      final r = profile[k][0], h = profile[k][1];
      final flags = profile[k].length > 2 ? profile[k][2].round() : 0;
      final rr = (flags & 2) != 0 ? 1 : role;
      for (var j = 0; j < segments; j++) {
        addVertex(ox + r * cs[j], oy + h, oz + r * sn[j], nr * cs[j], nh, nr * sn[j], rr);
      }
      return start;
    }

    for (var k = 0; k < n; k++) {
      final prev = k > 0 ? segN[k - 1] : segN[0];
      final next = k < n - 1 ? segN[k] : segN[n - 2];
      final sharp = profile[k].length > 2 && (profile[k][2].round() & 1) != 0;
      if (sharp) {
        ringsOut.add(makeRing(k, prev[0], prev[1]));
        ringsIn.add(makeRing(k, next[0], next[1]));
      } else {
        var nr = prev[0] + next[0], nh = prev[1] + next[1];
        final l = math.sqrt(nr * nr + nh * nh);
        if (l < 1e-9) {
          nr = prev[0];
          nh = prev[1];
        } else {
          nr /= l;
          nh /= l;
        }
        final ring = makeRing(k, nr, nh);
        ringsOut.add(ring);
        ringsIn.add(ring);
      }
    }
    for (var k = 0; k < n - 1; k++) {
      final a = ringsIn[k];
      final b = ringsOut[k + 1];
      for (var j = 0; j < segments; j++) {
        final j2 = (j + 1) % segments;
        addTri(a + j, a + j2, b + j);
        addTri(a + j2, b + j2, b + j);
      }
    }
  }

  void sphere(double cx, double cy, double cz, double radius, int segments, {int role = 0}) {
    final rings = math.max(4, segments ~/ 2);
    final profile = <List<double>>[];
    for (var i = 0; i <= rings; i++) {
      final t = math.pi * i / rings;
      profile.add([radius * math.sin(t), -radius * math.cos(t)]);
    }
    lathe(profile, math.max(6, segments), role: role, ox: cx, oy: cy, oz: cz);
  }

  /// Axis-aligned box rotated by [rotY] about its own centre (flat shaded).
  void box(double cx, double cy, double cz, double sx, double sy, double sz,
      {int role = 0, double rotY = 0}) {
    final c = math.cos(rotY), s = math.sin(rotY);
    final hx = sx / 2, hy = sy / 2, hz = sz / 2;
    List<double> rot(double x, double z) => [x * c + z * s, -x * s + z * c];
    void face(List<List<double>> pts, double nx, double ny, double nz) {
      final rn = rot(nx, nz);
      final ids = <int>[];
      for (final p in pts) {
        final r = rot(p[0], p[2]);
        ids.add(addVertex(cx + r[0], cy + p[1], cz + r[1], rn[0], ny, rn[1], role));
      }
      addTri(ids[0], ids[1], ids[2]);
      addTri(ids[0], ids[2], ids[3]);
    }

    face([[-hx, -hy, hz], [hx, -hy, hz], [hx, hy, hz], [-hx, hy, hz]], 0, 0, 1);
    face([[hx, -hy, -hz], [-hx, -hy, -hz], [-hx, hy, -hz], [hx, hy, -hz]], 0, 0, -1);
    face([[hx, -hy, hz], [hx, -hy, -hz], [hx, hy, -hz], [hx, hy, hz]], 1, 0, 0);
    face([[-hx, -hy, -hz], [-hx, -hy, hz], [-hx, hy, hz], [-hx, hy, -hz]], -1, 0, 0);
    face([[-hx, hy, hz], [hx, hy, hz], [hx, hy, -hz], [-hx, hy, -hz]], 0, 1, 0);
    face([[-hx, -hy, -hz], [hx, -hy, -hz], [hx, -hy, hz], [-hx, -hy, hz]], 0, -1, 0);
  }

  /// Pillowy extrusion of a 2D outline (x,y) with half thickness [w].
  /// The outline is mirrored in Z with an elliptical cross-section.
  void pillow(List<List<double>> outline, double w, {int role = 0, int slices = 6}) {
    // Ensure CCW orientation.
    var area = 0.0;
    for (var i = 0; i < outline.length; i++) {
      final a = outline[i], b = outline[(i + 1) % outline.length];
      area += a[0] * b[1] - b[0] * a[1];
    }
    final poly = area < 0 ? outline.reversed.toList() : outline;
    var cx = 0.0, cy = 0.0;
    for (final p in poly) {
      cx += p[0];
      cy += p[1];
    }
    cx /= poly.length;
    cy /= poly.length;
    final vStart = vertexCount;
    final tStart = triCount;
    final ts = <double>[];
    for (var k = -slices; k <= slices; k++) {
      ts.add(k / slices * 0.96);
    }
    final m = poly.length;
    final rings = <int>[];
    for (final t in ts) {
      final z = t * w;
      final s = math.sqrt(1 - t * t);
      rings.add(vertexCount);
      for (final p in poly) {
        addVertex(cx + (p[0] - cx) * s, cy + (p[1] - cy) * s, z, 0, 0, 1, role);
      }
    }
    for (var k = 0; k < ts.length - 1; k++) {
      final a = rings[k], b = rings[k + 1];
      for (var i = 0; i < m; i++) {
        final i2 = (i + 1) % m;
        addTri(a + i, a + i2, b + i2);
        addTri(a + i, b + i2, b + i);
      }
    }
    final capFront = addVertex(cx, cy, w, 0, 0, 1, role);
    final capBack = addVertex(cx, cy, -w, 0, 0, -1, role);
    final last = rings.last, first = rings.first;
    for (var i = 0; i < m; i++) {
      final i2 = (i + 1) % m;
      addTri(capFront, last + i, last + i2);
      addTri(capBack, first + i2, first + i);
    }
    computeNormals(vStart, tStart);
  }
}
