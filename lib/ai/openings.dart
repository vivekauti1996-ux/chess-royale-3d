import 'dart:math';

class OpeningLine {
  final String name;
  final String eco;
  final List<String> san;
  const OpeningLine(this.name, this.eco, this.san);
}

List<String> _s(String s) => s.split(' ');

/// Compact opening book used for opening naming and AI book moves.
final List<OpeningLine> kOpenings = [
  OpeningLine("King's Pawn Game", 'C20', _s('e4')),
  OpeningLine("Queen's Pawn Game", 'D00', _s('d4')),
  OpeningLine('English Opening', 'A10', _s('c4')),
  OpeningLine('Réti Opening', 'A04', _s('Nf3')),
  OpeningLine("Bird's Opening", 'A02', _s('f4')),
  OpeningLine('Open Game', 'C20', _s('e4 e5')),
  OpeningLine("King's Gambit", 'C30', _s('e4 e5 f4')),
  OpeningLine('Vienna Game', 'C25', _s('e4 e5 Nc3')),
  OpeningLine("Petrov's Defence", 'C42', _s('e4 e5 Nf3 Nf6')),
  OpeningLine('Italian Game', 'C50', _s('e4 e5 Nf3 Nc6 Bc4')),
  OpeningLine('Giuoco Piano', 'C53', _s('e4 e5 Nf3 Nc6 Bc4 Bc5')),
  OpeningLine('Evans Gambit', 'C51', _s('e4 e5 Nf3 Nc6 Bc4 Bc5 b4')),
  OpeningLine('Two Knights Defence', 'C55', _s('e4 e5 Nf3 Nc6 Bc4 Nf6')),
  OpeningLine('Ruy Lopez', 'C60', _s('e4 e5 Nf3 Nc6 Bb5')),
  OpeningLine('Ruy Lopez: Morphy Defence', 'C70', _s('e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6 O-O')),
  OpeningLine('Scotch Game', 'C45', _s('e4 e5 Nf3 Nc6 d4 exd4 Nxd4')),
  OpeningLine('Four Knights Game', 'C47', _s('e4 e5 Nf3 Nc6 Nc3 Nf6')),
  OpeningLine('Sicilian Defence', 'B20', _s('e4 c5')),
  OpeningLine('Sicilian: Open', 'B30', _s('e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3')),
  OpeningLine('Sicilian: Najdorf', 'B90', _s('e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 a6')),
  OpeningLine('Sicilian: Sveshnikov', 'B33', _s('e4 c5 Nf3 Nc6 d4 cxd4 Nxd4 Nf6 Nc3 e5')),
  OpeningLine('French Defence', 'C00', _s('e4 e6')),
  OpeningLine('French: Advance', 'C02', _s('e4 e6 d4 d5 e5')),
  OpeningLine('Caro-Kann Defence', 'B10', _s('e4 c6')),
  OpeningLine('Caro-Kann: Classical', 'B18', _s('e4 c6 d4 d5 Nc3 dxe4 Nxe4 Bf5')),
  OpeningLine('Pirc Defence', 'B07', _s('e4 d6 d4 Nf6 Nc3 g6')),
  OpeningLine('Scandinavian Defence', 'B01', _s('e4 d5')),
  OpeningLine("Alekhine's Defence", 'B02', _s('e4 Nf6')),
  OpeningLine("Queen's Gambit", 'D06', _s('d4 d5 c4')),
  OpeningLine("Queen's Gambit Declined", 'D30', _s('d4 d5 c4 e6 Nc3 Nf6')),
  OpeningLine("Queen's Gambit Accepted", 'D20', _s('d4 d5 c4 dxc4')),
  OpeningLine('Slav Defence', 'D10', _s('d4 d5 c4 c6')),
  OpeningLine('London System', 'D02', _s('d4 d5 Nf3 Nf6 Bf4')),
  OpeningLine('Dutch Defence', 'A80', _s('d4 f5')),
  OpeningLine('Indian Defence', 'A45', _s('d4 Nf6')),
  OpeningLine("King's Indian Defence", 'E60', _s('d4 Nf6 c4 g6')),
  OpeningLine("King's Indian: Classical", 'E90', _s('d4 Nf6 c4 g6 Nc3 Bg7 e4 d6 Nf3 O-O')),
  OpeningLine('Nimzo-Indian Defence', 'E20', _s('d4 Nf6 c4 e6 Nc3 Bb4')),
  OpeningLine("Queen's Indian Defence", 'E12', _s('d4 Nf6 c4 e6 Nf3 b6')),
  OpeningLine('Grünfeld Defence', 'D80', _s('d4 Nf6 c4 g6 Nc3 d5')),
  OpeningLine('English: Symmetrical', 'A30', _s('c4 c5 Nf3 Nf6 Nc3 Nc6')),
];

class OpeningBook {
  /// Longest opening name matching the beginning of [san].
  static OpeningLine? identify(List<String> san) {
    OpeningLine? best;
    for (final o in kOpenings) {
      if (o.san.length <= san.length) {
        var ok = true;
        for (var i = 0; i < o.san.length; i++) {
          if (o.san[i] != san[i]) {
            ok = false;
            break;
          }
        }
        if (ok && (best == null || o.san.length > best.san.length)) best = o;
      }
    }
    return best;
  }

  /// A book continuation for [san] or null when out of book.
  static String? suggest(List<String> san, {Random? rnd}) {
    final cands = <String>[];
    for (final o in kOpenings) {
      if (o.san.length > san.length) {
        var ok = true;
        for (var i = 0; i < san.length; i++) {
          if (o.san[i] != san[i]) {
            ok = false;
            break;
          }
        }
        if (ok) cands.add(o.san[san.length]);
      }
    }
    if (cands.isEmpty) return null;
    return cands[(rnd ?? Random()).nextInt(cands.length)];
  }
}
