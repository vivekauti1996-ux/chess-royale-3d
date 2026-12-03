/// Core chess constants shared by the rules engine, AI and UI.
/// Board uses 0x88 square indices: sq = rank * 16 + file (a1 = 0, h8 = 119).
library;

const int WHITE = 0;
const int BLACK = 1;

const int PAWN = 1;
const int KNIGHT = 2;
const int BISHOP = 3;
const int ROOK = 4;
const int QUEEN = 5;
const int KING = 6;

const int FLAG_CAPTURE = 1;
const int FLAG_EP = 2;
const int FLAG_KSIDE = 4;
const int FLAG_QSIDE = 8;
const int FLAG_DOUBLE = 16;

const List<int> KNIGHT_DIRS = [33, 31, 18, 14, -14, -18, -31, -33];
const List<int> KING_DIRS = [16, -16, 1, -1, 17, 15, -15, -17];
const List<int> BISHOP_DIRS = [17, 15, -15, -17];
const List<int> ROOK_DIRS = [16, -16, 1, -1];

const List<int> PIECE_VALUES = [0, 100, 320, 330, 500, 900, 0];

int moveFrom(int m) => m & 127;
int moveTo(int m) => (m >> 7) & 127;
int movePromo(int m) => (m >> 14) & 7;
int moveFlags(int m) => (m >> 17) & 31;
int makeMove(int from, int to, int promo, int flags) =>
    from | (to << 7) | (promo << 14) | (flags << 17);

int pieceColor(int p) => p >> 3;
int pieceType(int p) => p & 7;
int makePiece(int color, int type) => type | (color << 3);

bool validSquare(int sq) => (sq & 0x88) == 0;
int squareFile(int sq) => sq & 7;
int squareRank(int sq) => sq >> 4;

String squareName(int sq) =>
    'abcdefgh'[sq & 7] + ((sq >> 4) + 1).toString();

int squareFromName(String n) =>
    (n.codeUnitAt(0) - 97) + (int.parse(n[1]) - 1) * 16;

const String startFen =
    'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

enum GameResult { ongoing, whiteWins, blackWins, draw }

enum Termination {
  none,
  checkmate,
  stalemate,
  insufficientMaterial,
  threefoldRepetition,
  fivefoldRepetition,
  fiftyMoveRule,
  seventyFiveMoveRule,
  agreement,
  resignation,
  timeout,
  abandoned,
}

String terminationLabel(Termination t) {
  switch (t) {
    case Termination.checkmate:
      return 'Checkmate';
    case Termination.stalemate:
      return 'Stalemate';
    case Termination.insufficientMaterial:
      return 'Insufficient material';
    case Termination.threefoldRepetition:
      return 'Threefold repetition';
    case Termination.fivefoldRepetition:
      return 'Fivefold repetition';
    case Termination.fiftyMoveRule:
      return 'Fifty-move rule';
    case Termination.seventyFiveMoveRule:
      return 'Seventy-five-move rule';
    case Termination.agreement:
      return 'Draw by agreement';
    case Termination.resignation:
      return 'Resignation';
    case Termination.timeout:
      return 'Timeout';
    case Termination.abandoned:
      return 'Abandoned';
    case Termination.none:
      return '';
  }
}

String pieceLetter(int type) => ' PNBRQK'[type];
