import 'package:flutter_test/flutter_test.dart';
import 'package:chess_royale_3d/chess_engine/types.dart';
import 'package:chess_royale_3d/presentation/widgets/board/mesh.dart';
import 'package:chess_royale_3d/presentation/widgets/board/piece_models.dart';

void main() {
  for (final seg in [12, 18, 28]) {
    for (final t in [PAWN, KNIGHT, BISHOP, ROOK, QUEEN, KING]) {
      test('piece $t @ $seg segments has valid, outward-wound geometry', () {
        final m = PieceModels.get(t, seg);
        final meshes = <Mesh>[m.body, ...m.extras];
        for (final mesh in meshes) {
          expect(mesh.vertexCount, lessThan(65535));
          var bad = 0;
          var tris = 0;
          for (var i = 0; i < mesh.idx.length; i += 3) {
            final a = mesh.idx[i], b = mesh.idx[i + 1], c = mesh.idx[i + 2];
            final ux = mesh.pos[b * 3] - mesh.pos[a * 3], uy = mesh.pos[b * 3 + 1] - mesh.pos[a * 3 + 1], uz = mesh.pos[b * 3 + 2] - mesh.pos[a * 3 + 2];
            final vx = mesh.pos[c * 3] - mesh.pos[a * 3], vy = mesh.pos[c * 3 + 1] - mesh.pos[a * 3 + 1], vz = mesh.pos[c * 3 + 2] - mesh.pos[a * 3 + 2];
            final nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
            final d = nx * (mesh.nor[a * 3] + mesh.nor[b * 3] + mesh.nor[c * 3]) +
                ny * (mesh.nor[a * 3 + 1] + mesh.nor[b * 3 + 1] + mesh.nor[c * 3 + 1]) +
                nz * (mesh.nor[a * 3 + 2] + mesh.nor[b * 3 + 2] + mesh.nor[c * 3 + 2]);
            tris++;
            if (d < -1e-6) bad++;
          }
          expect(bad, 0, reason: '$bad of $tris triangles wound inward');
        }
      });
    }
  }
}
