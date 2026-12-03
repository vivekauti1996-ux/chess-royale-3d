import 'package:flutter/material.dart';

import '../../../data/models/settings.dart';

class BoardTheme {
  final String name;
  final Color lightA, lightB, darkA, darkB;
  final Color vein;
  final double veinOpacity;
  final Color frameA, frameB, frameInlay;
  final Color? neonEdge; // glowing grid lines (Neon Cyber)
  final bool glass;
  final Color labelColor;
  const BoardTheme({
    required this.name,
    required this.lightA,
    required this.lightB,
    required this.darkA,
    required this.darkB,
    required this.vein,
    required this.veinOpacity,
    required this.frameA,
    required this.frameB,
    required this.frameInlay,
    this.neonEdge,
    this.glass = false,
    required this.labelColor,
  });
}

const List<BoardTheme> kBoardThemes = [
  BoardTheme(
    name: 'Luxury Marble',
    lightA: Color(0xFFF7F2E8), lightB: Color(0xFFE6DFCF),
    darkA: Color(0xFF2B2D36), darkB: Color(0xFF16171D),
    vein: Color(0xFFD6AF62), veinOpacity: 0.28,
    frameA: Color(0xFFF2D99A), frameB: Color(0xFF9C7A32), frameInlay: Color(0xFF3B2A0C),
    labelColor: Color(0xFF3B2A0C),
  ),
  BoardTheme(
    name: 'Royal Gold',
    lightA: Color(0xFFFBEBC0), lightB: Color(0xFFEBCB85),
    darkA: Color(0xFFB8893A), darkB: Color(0xFF8E6420),
    vein: Color(0xFFFFFFFF), veinOpacity: 0.18,
    frameA: Color(0xFFFFE9A8), frameB: Color(0xFF8A6417), frameInlay: Color(0xFF2B1D05),
    labelColor: Color(0xFF2B1D05),
  ),
  BoardTheme(
    name: 'Classic Walnut',
    lightA: Color(0xFFF0D8B0), lightB: Color(0xFFE0BE8A),
    darkA: Color(0xFF6B4328), darkB: Color(0xFF4E2F1B),
    vein: Color(0xFF3A210F), veinOpacity: 0.22,
    frameA: Color(0xFF7B4E2E), frameB: Color(0xFF3E2414), frameInlay: Color(0xFFD6AF62),
    labelColor: Color(0xFFF2D99A),
  ),
  BoardTheme(
    name: 'Obsidian Black',
    lightA: Color(0xFFD5DAE4), lightB: Color(0xFFAEB5C4),
    darkA: Color(0xFF22242D), darkB: Color(0xFF0E0F14),
    vein: Color(0xFFFFFFFF), veinOpacity: 0.12,
    frameA: Color(0xFFDCE1E8), frameB: Color(0xFF6C7384), frameInlay: Color(0xFF101116),
    labelColor: Color(0xFF101116),
  ),
  BoardTheme(
    name: 'Emerald Green',
    lightA: Color(0xFFF6FAF0), lightB: Color(0xFFDDE8D2),
    darkA: Color(0xFF1F6B58), darkB: Color(0xFF0F3A30),
    vein: Color(0xFFD6AF62), veinOpacity: 0.20,
    frameA: Color(0xFFF2D99A), frameB: Color(0xFF9C7A32), frameInlay: Color(0xFF0B2A22),
    labelColor: Color(0xFF0B2A22),
  ),
  BoardTheme(
    name: 'Crystal Glass',
    lightA: Color(0xFFF7FBFF), lightB: Color(0xFFD6E8FA),
    darkA: Color(0xFF86AEDD), darkB: Color(0xFF5C86BA),
    vein: Color(0xFFFFFFFF), veinOpacity: 0.35,
    frameA: Color(0xFFEAF4FF), frameB: Color(0xFF7FA0C8), frameInlay: Color(0xFF28446A),
    glass: true,
    labelColor: Color(0xFF28446A),
  ),
  BoardTheme(
    name: 'Neon Cyber',
    lightA: Color(0xFF222C4A), lightB: Color(0xFF1A2238),
    darkA: Color(0xFF12172B), darkB: Color(0xFF0B0F1E),
    vein: Color(0xFF00E5FF), veinOpacity: 0.10,
    frameA: Color(0xFF2A3358), frameB: Color(0xFF0D1226), frameInlay: Color(0xFFFF2BD6),
    neonEdge: Color(0xFF00E5FF),
    labelColor: Color(0xFF00E5FF),
  ),
];

/// Applies custom light/dark square colours from settings.
BoardTheme resolveBoardTheme(AppSettings s) {
  final base = kBoardThemes[s.boardTheme.clamp(0, kBoardThemes.length - 1).toInt()];
  if (s.customLight == 0 && s.customDark == 0) return base;
  Color shade(Color c, double f) => Color.fromARGB(
      255,
      (c.red * f).round().clamp(0, 255).toInt(),
      (c.green * f).round().clamp(0, 255).toInt(),
      (c.blue * f).round().clamp(0, 255).toInt());
  final l = s.customLight != 0 ? Color(s.customLight) : base.lightA;
  final d = s.customDark != 0 ? Color(s.customDark) : base.darkA;
  return BoardTheme(
    name: base.name,
    lightA: s.customLight != 0 ? l : base.lightA,
    lightB: s.customLight != 0 ? shade(l, 0.9) : base.lightB,
    darkA: s.customDark != 0 ? d : base.darkA,
    darkB: s.customDark != 0 ? shade(d, 0.78) : base.darkB,
    vein: base.vein,
    veinOpacity: base.veinOpacity,
    frameA: base.frameA,
    frameB: base.frameB,
    frameInlay: base.frameInlay,
    neonEdge: base.neonEdge,
    glass: base.glass,
    labelColor: base.labelColor,
  );
}

/// Surface description used by the software shader.
class PieceMaterial {
  final Color base;
  final Color detail;
  final double ambient;
  final double diffuse;
  final double specular;
  final double shininess;
  final Color specColor;
  final Color? rim;
  final double rimStrength;
  final double alpha;
  const PieceMaterial({
    required this.base,
    required this.detail,
    this.ambient = 0.38,
    this.diffuse = 0.75,
    this.specular = 0.7,
    this.shininess = 40,
    this.specColor = const Color(0xFFFFFFFF),
    this.rim,
    this.rimStrength = 0,
    this.alpha = 1,
  });
}

class PieceTheme {
  final String name;
  final PieceMaterial white;
  final PieceMaterial black;
  const PieceTheme(this.name, this.white, this.black);
}

const List<PieceTheme> kPieceThemes = [
  PieceTheme(
    'Classic Staunton',
    PieceMaterial(base: Color(0xFFF1E9D8), detail: Color(0xFFD6AF62), specular: 0.55, shininess: 55, specColor: Color(0xFFFFF6DD)),
    PieceMaterial(base: Color(0xFF191A20), detail: Color(0xFFDCE1E8), specular: 0.95, shininess: 70, ambient: 0.38, specColor: Color(0xFFDCE6FF)),
  ),
  PieceTheme(
    'Royal Gold',
    PieceMaterial(base: Color(0xFFE9C46A), detail: Color(0xFFFFF3C4), specular: 0.95, shininess: 45, specColor: Color(0xFFFFE9A8)),
    PieceMaterial(base: Color(0xFF5B3F14), detail: Color(0xFFD6AF62), specular: 0.9, shininess: 50, ambient: 0.38, specColor: Color(0xFFE8C26B)),
  ),
  PieceTheme(
    'Silver Metallic',
    PieceMaterial(base: Color(0xFFE2E6EC), detail: Color(0xFFFFFFFF), specular: 1.0, shininess: 60, specColor: Color(0xFFFFFFFF)),
    PieceMaterial(base: Color(0xFF3A3F4A), detail: Color(0xFF9AA3B2), specular: 0.95, shininess: 60, ambient: 0.36, specColor: Color(0xFFB8C4DA)),
  ),
  PieceTheme(
    'Crystal Glass',
    PieceMaterial(base: Color(0xFFDFF3FF), detail: Color(0xFFFFFFFF), specular: 1.0, shininess: 80, alpha: 0.82, rim: Color(0xFFBFEFFF), rimStrength: 0.55),
    PieceMaterial(base: Color(0xFF34406A), detail: Color(0xFF8FB5FF), specular: 1.0, shininess: 80, alpha: 0.88, ambient: 0.3, rim: Color(0xFF8FB5FF), rimStrength: 0.5),
  ),
  PieceTheme(
    'Luxury Marble',
    PieceMaterial(base: Color(0xFFF4F1EA), detail: Color(0xFFBDB5A5), specular: 0.45, shininess: 35),
    PieceMaterial(base: Color(0xFF282A32), detail: Color(0xFF6B6F7C), specular: 0.7, shininess: 45, ambient: 0.3),
  ),
  PieceTheme(
    'Futuristic Neon',
    PieceMaterial(base: Color(0xFF0F2A3A), detail: Color(0xFF00E5FF), specular: 0.8, shininess: 70, ambient: 0.28, rim: Color(0xFF00E5FF), rimStrength: 0.95),
    PieceMaterial(base: Color(0xFF2A0F2E), detail: Color(0xFFFF2BD6), specular: 0.8, shininess: 70, ambient: 0.28, rim: Color(0xFFFF2BD6), rimStrength: 0.95),
  ),
];

class BackgroundTheme {
  final String name;
  final List<Color> colors;
  final Color glow;
  const BackgroundTheme(this.name, this.colors, this.glow);
}

const List<BackgroundTheme> kBackgrounds = [
  BackgroundTheme('Obsidian Night', [Color(0xFF101116), Color(0xFF171C2B), Color(0xFF0B0C10)], Color(0xFFD6AF62)),
  BackgroundTheme('Midnight Navy', [Color(0xFF171C2B), Color(0xFF22305A), Color(0xFF0E1222)], Color(0xFF6C8CFF)),
  BackgroundTheme('Emerald Hall', [Color(0xFF0B2A22), Color(0xFF174D40), Color(0xFF07140F)], Color(0xFF7FE0B8)),
  BackgroundTheme('Royal Burgundy', [Color(0xFF2A0F1A), Color(0xFF4A1A2C), Color(0xFF14070C)], Color(0xFFFFB3A0)),
  BackgroundTheme('Aurora', [Color(0xFF0E1A2B), Color(0xFF1B3B4B), Color(0xFF2A1B4B)], Color(0xFF00E5FF)),
];
