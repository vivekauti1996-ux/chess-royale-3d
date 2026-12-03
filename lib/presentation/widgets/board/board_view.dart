import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../chess_engine/board_event.dart';
import '../../../chess_engine/types.dart';
import '../../../data/models/settings.dart';
import 'board2d.dart';
import 'board_painter.dart';
import 'board_themes.dart';
import 'camera.dart';
import 'piece_models.dart';

class _MoveAnim {
  final int fromSq, toSq, piece;
  final double t0, dur, arc;
  final int promoted;
  _MoveAnim(this.fromSq, this.toSq, this.piece, this.t0, this.dur, this.arc, this.promoted);
}

class _Ghost {
  final int piece, sq;
  final double t0, dur;
  bool burst = false;
  _Ghost(this.piece, this.sq, this.t0, this.dur);
}

/// Interactive 3D chessboard (with automatic 2D fallback).
class BoardView extends StatefulWidget {
  final Uint8List board; // 0x88 board snapshot
  final AppSettings settings;
  final bool flipped;
  final int selected;
  final List<int> targets;
  final int lastFrom, lastTo;
  final int checkSquare;
  final int mateSquare; // king square of the checkmated side (-1 if none)
  final BoardEvent? event;
  final List<List<int>> arrows; // [from,to]
  final List<int> highlights;
  final bool interactive;
  final bool showcase; // auto-rotating menu board
  final ValueChanged<int>? onSquareTap;
  final VoidCallback? onPerformanceLow;

  const BoardView({
    super.key,
    required this.board,
    required this.settings,
    this.flipped = false,
    this.selected = -1,
    this.targets = const [],
    this.lastFrom = -1,
    this.lastTo = -1,
    this.checkSquare = -1,
    this.mateSquare = -1,
    this.event,
    this.arrows = const [],
    this.highlights = const [],
    this.interactive = true,
    this.showcase = false,
    this.onSquareTap,
    this.onPerformanceLow,
  });

  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> with SingleTickerProviderStateMixin {
  static const List<double> _pitchPresets = [0.66, 0.95, 1.18, 1.45];

  late final Ticker _ticker;
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);
  final BoardScene _scene = BoardScene();
  late final BoardPainter _painter;
  Duration _last = Duration.zero;
  double _t = 0;
  Size _size = Size.zero;

  double _flipYaw = 0;
  double _userYaw = 0;
  double _pitch = 0.95;
  double _zoom = 1.0;
  double _startZoom = 1.0;
  Offset _lastFocal = Offset.zero;

  final List<_MoveAnim> _moves = [];
  final List<_Ghost> _ghosts = [];
  double _liftT0 = -10;
  double _mateT0 = -10;
  int _mateSq = -1;
  int _handledSeq = -1;

  // adaptive quality
  int _autoQuality = 1;
  double _emaDt = 0.016;
  int _slowFrames = 0;
  bool _force2D = false;

  AppSettings get _s => widget.settings;
  double get _speed => _s.animSpeed.clamp(0.4, 2.5).toDouble();

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _painter = BoardPainter(_scene, _frame);
    _pitch = _pitchPresets[_s.cameraPreset.clamp(0, 3).toInt()];
    _flipYaw = widget.flipped ? math.pi : 0;
    _applySettings();
    _buildScene();
    if (widget.showcase || widget.checkSquare >= 0) _ensureTicker();
  }

  bool _sameList(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  bool _sameArrows(List<List<int>> a, List<List<int>> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i][0] != b[i][0] || a[i][1] != b[i][1]) return false;
    }
    return true;
  }

  @override
  void didUpdateWidget(BoardView old) {
    super.didUpdateWidget(old);
    final settingsChanged = !identical(old.settings, widget.settings);
    final boardChanged = !identical(old.board, widget.board);
    final changed = settingsChanged ||
        boardChanged ||
        old.flipped != widget.flipped ||
        old.selected != widget.selected ||
        old.lastFrom != widget.lastFrom ||
        old.lastTo != widget.lastTo ||
        old.checkSquare != widget.checkSquare ||
        old.mateSquare != widget.mateSquare ||
        !_sameList(old.targets, widget.targets) ||
        !_sameList(old.highlights, widget.highlights) ||
        !_sameArrows(old.arrows, widget.arrows);
    if (!changed) return;
    if (old.settings.cameraPreset != _s.cameraPreset) {
      _pitch = _pitchPresets[_s.cameraPreset.clamp(0, 3).toInt()];
    }
    if (settingsChanged) _applySettings();
    if (boardChanged) {
      final ev = widget.event;
      if (ev != null && ev.seq != _handledSeq) {
        _handledSeq = ev.seq;
        _startEvent(ev);
      } else if (ev == null) {
        _moves.clear();
        _ghosts.clear();
      }
    }
    if (old.selected != widget.selected) _liftT0 = _t;
    if (widget.mateSquare >= 0 && _mateSq != widget.mateSquare) {
      _mateSq = widget.mateSquare;
      _mateT0 = _t + 0.5 / _speed;
      _burst(widget.mateSquare, 40, const Color(0xFFFFD27A), 2.5);
    } else if (widget.mateSquare < 0) {
      _mateSq = -1;
    }
    _buildScene();
    _ensureTicker();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _applySettings() {
    _scene.theme = resolveBoardTheme(_s);
    _scene.pieceTheme = kPieceThemes[_s.pieceTheme.clamp(0, kPieceThemes.length - 1).toInt()];
    _scene.coordinates = _s.showCoordinates;
    final q = _s.quality;
    if (q == 0) {
      _scene.quality = _autoQuality;
    } else if (q <= 3) {
      _scene.quality = q;
    } else {
      _scene.quality = 3;
    }
    _scene.reflections = _scene.quality == 1;
  }

  void _ensureTicker() {
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  bool _needsTicker() {
    return widget.showcase ||
        _moves.isNotEmpty ||
        _ghosts.isNotEmpty ||
        _scene.particles.isNotEmpty ||
        widget.checkSquare >= 0 ||
        (_flipTarget - _flipYaw).abs() > 0.002 ||
        _t - _liftT0 < 0.35 ||
        (_mateSq >= 0 && _t - _mateT0 < 1.2);
  }

  double get _flipTarget => widget.flipped ? math.pi : 0;

  // ------------------------------------------------------------ animation

  static double _sqX(int sq) => (sq & 7) - 3.5;
  static double _sqZ(int sq) => 3.5 - (sq >> 4);

  void _startEvent(BoardEvent ev) {
    if (ev.undo) {
      _moves.clear();
      _ghosts.clear();
      return;
    }
    final dur = 0.46 / _speed;
    final isKnight = pieceType(ev.piece) == KNIGHT;
    _moves.clear();
    _ghosts.clear();
    _moves.add(_MoveAnim(ev.from, ev.to, ev.piece, _t, dur, isKnight ? 0.75 : 0.28, ev.promoted));
    if (ev.rookFrom >= 0) {
      _moves.add(_MoveAnim(ev.rookFrom, ev.rookTo, makePiece(pieceColor(ev.piece), ROOK), _t + 0.05, dur, 0.3, 0));
    }
    if (ev.captured != 0 && ev.capSq >= 0) {
      _ghosts.add(_Ghost(ev.captured, ev.capSq, _t + dur * 0.55, 0.55 / _speed));
    }
  }

  void _burst(int sq, int count, Color color, double speed) {
    final rnd = math.Random();
    final x = _sqX(sq), z = _sqZ(sq);
    for (var i = 0; i < count; i++) {
      final a = rnd.nextDouble() * 2 * math.pi;
      final v = (0.4 + rnd.nextDouble()) * speed;
      _scene.particles.add(Particle(x, 0.6 + rnd.nextDouble() * 0.5, z, math.cos(a) * v, 1.2 + rnd.nextDouble() * 2.2,
          math.sin(a) * v, 0.7 + rnd.nextDouble() * 0.8, 0.045 + rnd.nextDouble() * 0.04, color));
    }
    if (_scene.particles.length > 220) {
      _scene.particles.removeRange(0, _scene.particles.length - 220);
    }
  }

  static double _easeInOut(double u) => u < 0.5 ? 2 * u * u : 1 - math.pow(-2 * u + 2, 2) / 2;
  static double _easeOut(double u) => 1 - (1 - u) * (1 - u);

  bool _skipFrame = false;

  void _onTick(Duration elapsed) {
    // The menu showcase runs at ~30 fps to save battery.
    if (widget.showcase && _moves.isEmpty && _ghosts.isEmpty) {
      _skipFrame = !_skipFrame;
      if (_skipFrame) return;
    }
    var dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (dt < 0) dt = 0;
    if (dt > 0.05) dt = 0.05;
    _t += dt;

    // Adaptive quality: only measured while animating continuously.
    if (_s.quality == 0 && dt > 0) {
      _emaDt = _emaDt * 0.92 + dt * 0.08;
      if (_emaDt > 0.030) {
        _slowFrames++;
      } else {
        _slowFrames = math.max(0, _slowFrames - 1);
      }
      if (_slowFrames > 90) {
        _slowFrames = 0;
        if (_autoQuality < 3) {
          _autoQuality++;
          _applySettings();
        } else if (!_force2D && _emaDt > 0.045) {
          _force2D = true;
          widget.onPerformanceLow?.call();
          if (mounted) setState(() {});
        }
      }
    }

    // camera
    _flipYaw += (_flipTarget - _flipYaw) * (1 - math.exp(-dt * 6.0));
    if ((_flipTarget - _flipYaw).abs() < 0.002) _flipYaw = _flipTarget;
    if (widget.showcase) _userYaw += dt * 0.22;

    // particles
    for (final p in _scene.particles) {
      p.life -= dt;
      p.vy -= 3.6 * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.z += p.vz * dt;
      if (p.y < 0.02) {
        p.y = 0.02;
        p.vy = -p.vy * 0.3;
      }
    }
    _scene.particles.removeWhere((p) => p.life <= 0);

    _moves.removeWhere((m) => _t - m.t0 >= m.dur);
    // finished moves with promotion get a particle pop
    _ghosts.removeWhere((g) => _t - g.t0 >= g.dur);
    for (final g in _ghosts) {
      if (!g.burst && _t >= g.t0) {
        g.burst = true;
        _burst(g.sq, 14, const Color(0xFFF2D99A), 1.2);
      }
    }

    _buildScene();
    _frame.value++;
    if (!_needsTicker()) {
      _ticker.stop();
    }
  }

  void _buildScene() {
    final s = _scene;
    s.time = _t;
    s.yaw = _flipYaw + _userYaw;
    s.pitch = _pitch;
    s.zoom = _zoom;
    s.selected = widget.selected;
    s.lastFrom = widget.lastFrom;
    s.lastTo = widget.lastTo;
    s.checkSquare = widget.checkSquare;
    s.legalTargets = widget.targets.toSet();
    s.captureTargets = widget.targets.where((t) => t >= 0 && t < 128 && widget.board[t] != 0).toSet();
    // en-passant targets are captures too: pawn moving diagonally to empty square
    if (widget.selected >= 0 && pieceType(widget.board[widget.selected]) == PAWN) {
      for (final t in widget.targets) {
        if ((t & 7) != (widget.selected & 7)) s.captureTargets.add(t);
      }
    }
    s.highlights = widget.highlights.toSet();
    s.arrows = [
      for (final a in widget.arrows) ArrowSpec(a[0], a[1], const Color(0xFF38E0A0)),
    ];

    final pieces = <PieceInst>[];
    final board = widget.board;
    for (var sq = 0; sq < 128; sq++) {
      if ((sq & 0x88) != 0) {
        sq += 7;
        continue;
      }
      final pc = board[sq];
      if (pc == 0) continue;
      var x = _sqX(sq), z = _sqZ(sq);
      var lift = 0.0, scale = 1.0, tilt = 0.0;
      // moving animation
      for (final m in _moves) {
        if (m.toSq == sq && _t >= m.t0) {
          final u = ((_t - m.t0) / m.dur).clamp(0.0, 1.0).toDouble();
          final e = _easeInOut(u);
          x = _sqX(m.fromSq) + (_sqX(m.toSq) - _sqX(m.fromSq)) * e;
          z = _sqZ(m.fromSq) + (_sqZ(m.toSq) - _sqZ(m.fromSq)) * e;
          lift = math.sin(math.pi * u) * m.arc;
          if (m.promoted != 0) scale = 1 + 0.25 * math.sin(math.pi * u);
        } else if (m.toSq == sq && _t < m.t0) {
          x = _sqX(m.fromSq);
          z = _sqZ(m.fromSq);
        }
      }
      if (sq == widget.selected) {
        final u = ((_t - _liftT0) / 0.18).clamp(0.0, 1.0).toDouble();
        lift = math.max(lift, 0.34 * _easeOut(u) + 0.015 * math.sin(_t * 4));
      }
      if (widget.showcase) lift += 0.04 + 0.035 * math.sin(_t * 1.6 + sq * 0.7);
      if (sq == _mateSq && _t >= _mateT0) {
        final u = ((_t - _mateT0) / 0.9).clamp(0.0, 1.0).toDouble();
        tilt = -1.38 * u * u;
        lift -= 0.12 * u;
      }
      pieces.add(PieceInst(pieceType(pc), pieceColor(pc), x, z,
          lift: lift, scale: scale, tilt: tilt, square: sq));
    }
    for (final g in _ghosts) {
      if (_t < g.t0 - 0.0) {
        pieces.add(PieceInst(pieceType(g.piece), pieceColor(g.piece), _sqX(g.sq), _sqZ(g.sq)));
        continue;
      }
      final u = ((_t - g.t0) / g.dur).clamp(0.0, 1.0).toDouble();
      pieces.add(PieceInst(pieceType(g.piece), pieceColor(g.piece), _sqX(g.sq), _sqZ(g.sq),
          lift: 0.9 * u, scale: 1 - 0.45 * u, alpha: 1 - u, tilt: 0.5 * u));
    }
    s.pieces = pieces;
  }

  // ----------------------------------------------------------- hit testing

  int? _hit(Offset p) {
    if (_size == Size.zero) return null;
    final cam = BoardCamera(_size, _scene.yaw, _scene.pitch, _scene.zoom);
    int? best;
    var bestDepth = 1e9;
    for (final pc in _scene.pieces) {
      if (pc.square < 0 || pc.alpha < 0.9) continue;
      final h = PieceModels.heightOf(pc.type) * pc.scale;
      final b = cam.project(pc.x, 0.05 + pc.lift, pc.z);
      final t = cam.project(pc.x, h * 0.85 + pc.lift, pc.z);
      final r = cam.scaleAt(pc.x, 0.5, pc.z) * 0.36;
      final d = _distToSegment(p, b, t);
      if (d <= r) {
        final depth = cam.depthOf(pc.x, 0, pc.z);
        if (depth < bestDepth) {
          bestDepth = depth;
          best = pc.square;
        }
      }
    }
    if (best != null) return best;
    for (var r = 0; r < 8; r++) {
      for (var f = 0; f < 8; f++) {
        final x0 = f - 4.0, z0 = 3.0 - r;
        final path = Path()
          ..moveTo(cam.project(x0, 0, z0).dx, cam.project(x0, 0, z0).dy)
          ..lineTo(cam.project(x0 + 1, 0, z0).dx, cam.project(x0 + 1, 0, z0).dy)
          ..lineTo(cam.project(x0 + 1, 0, z0 + 1).dx, cam.project(x0 + 1, 0, z0 + 1).dy)
          ..lineTo(cam.project(x0, 0, z0 + 1).dx, cam.project(x0, 0, z0 + 1).dy)
          ..close();
        if (path.contains(p)) return r * 16 + f;
      }
    }
    return null;
  }

  static double _distToSegment(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final l2 = ab.dx * ab.dx + ab.dy * ab.dy;
    if (l2 < 1e-6) return (p - a).distance;
    var t = ((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / l2;
    t = t.clamp(0.0, 1.0).toDouble();
    return (p - Offset(a.dx + ab.dx * t, a.dy + ab.dy * t)).distance;
  }

  void _kick() {
    _buildScene();
    _frame.value++;
  }

  @override
  Widget build(BuildContext context) {
    if (_s.quality == 4 || _force2D) {
      return Board2D(
        board: widget.board,
        settings: _s,
        flipped: widget.flipped,
        selected: widget.selected,
        targets: widget.targets,
        lastFrom: widget.lastFrom,
        lastTo: widget.lastTo,
        checkSquare: widget.checkSquare,
        arrows: widget.arrows,
        highlights: widget.highlights,
        onSquareTap: widget.interactive ? widget.onSquareTap : null,
      );
    }
    return LayoutBuilder(builder: (context, c) {
      _size = Size(c.maxWidth, c.maxHeight);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onScaleStart: widget.interactive
            ? (d) {
                _lastFocal = d.focalPoint;
                _startZoom = _zoom;
              }
            : null,
        onScaleUpdate: widget.interactive
            ? (d) {
                final delta = d.focalPoint - _lastFocal;
                _lastFocal = d.focalPoint;
                if (d.pointerCount >= 2) {
                  _zoom = (_startZoom * d.scale).clamp(0.6, 1.9).toDouble();
                } else {
                  _userYaw += delta.dx * 0.008;
                  _pitch = (_pitch - delta.dy * 0.004).clamp(0.45, 1.5).toDouble();
                }
                _kick();
              }
            : null,
        onTapUp: widget.interactive && widget.onSquareTap != null
            ? (d) {
                final sq = _hit(d.localPosition);
                if (sq != null) widget.onSquareTap!(sq);
              }
            : null,
        onLongPress: widget.interactive
            ? () {
                _userYaw = 0;
                _zoom = 1;
                _pitch = _pitchPresets[_s.cameraPreset.clamp(0, 3).toInt()];
                _kick();
              }
            : null,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _painter,
            size: Size.infinite,
            isComplex: true,
            willChange: true,
          ),
        ),
      );
    });
  }
}
