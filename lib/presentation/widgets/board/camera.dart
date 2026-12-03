import 'dart:math' as math;
import 'dart:ui';

/// Simple orbit camera looking at the board centre. World: x = files (a..h),
/// y = up, z = ranks (rank 1 is +z, nearest the camera at yaw 0).
class BoardCamera {
  static const double camDist = 15.0;
  static const double targetY = 0.35;

  final double yaw;
  final double pitch;
  final double zoom;
  final Size size;
  late final double cosY, sinY, cosP, sinP, f, cx, cy;

  // Rows of the world->view rotation.
  late final double r00, r01, r02, r10, r11, r12, r20, r21, r22;

  BoardCamera(this.size, this.yaw, this.pitch, this.zoom) {
    cosY = math.cos(yaw);
    sinY = math.sin(yaw);
    cosP = math.cos(pitch);
    sinP = math.sin(pitch);
    final base = math.min(size.width, size.height * 1.12);
    f = base * 1.56 * zoom;
    cx = size.width / 2;
    cy = size.height * 0.52;
    r00 = cosY;
    r01 = 0;
    r02 = sinY;
    r10 = sinP * sinY;
    r11 = cosP;
    r12 = -sinP * cosY;
    r20 = -cosP * sinY;
    r21 = sinP;
    r22 = cosP * cosY;
  }

  /// World point to view space (x right, y up, z toward viewer).
  List<double> toView(double x, double y, double z) {
    final yy = y - targetY;
    return [
      r00 * x + r01 * yy + r02 * z,
      r10 * x + r11 * yy + r12 * z,
      r20 * x + r21 * yy + r22 * z,
    ];
  }

  Offset project(double x, double y, double z) {
    final v = toView(x, y, z);
    final depth = camDist - v[2];
    final k = f / depth;
    return Offset(cx + v[0] * k, cy - v[1] * k);
  }

  /// View-space depth (larger = farther from the camera).
  double depthOf(double x, double y, double z) {
    final v = toView(x, y, z);
    return camDist - v[2];
  }

  /// Pixels per world unit at the depth of the given world point.
  double scaleAt(double x, double y, double z) => f / depthOf(x, y, z);

  /// World offset (on the XZ plane) corresponding to a view-space direction.
  List<double> viewDirToWorldXZ(double vx, double vy, double vz) {
    // Inverse of an orthonormal matrix is its transpose.
    final wx = r00 * vx + r10 * vy + r20 * vz;
    final wz = r02 * vx + r12 * vy + r22 * vz;
    return [wx, wz];
  }
}
