class OnlineException implements Exception {
  final String message;
  OnlineException(this.message);
  @override
  String toString() => message;
}

class OnlineProfile {
  final String uid;
  final String name;
  final int rating;
  final int games;
  final int wins;
  final String friendCode;
  const OnlineProfile({
    required this.uid,
    required this.name,
    this.rating = 1200,
    this.games = 0,
    this.wins = 0,
    this.friendCode = '',
  });

  factory OnlineProfile.fromMap(String uid, Map<String, dynamic> m) => OnlineProfile(
        uid: uid,
        name: (m['name'] as String?) ?? 'Player',
        rating: (m['rating'] as num?)?.toInt() ?? 1200,
        games: (m['games'] as num?)?.toInt() ?? 0,
        wins: (m['wins'] as num?)?.toInt() ?? 0,
        friendCode: (m['friendCode'] as String?) ?? '',
      );
}

/// Server-authoritative online match document.
class OnlineMatch {
  final String id;
  final String code;
  final String whiteUid, blackUid;
  final String whiteName, blackName;
  final int whiteRating, blackRating;
  final int baseMs, incMs;
  final int whiteMs, blackMs;
  final int lastMoveAtMs;
  final String status; // waiting | active | finished
  final String result; // * | 1-0 | 0-1 | 1/2-1/2
  final String termination;
  final String fen;
  final List<String> moves;
  final String drawOfferBy; // uid or ''
  final String rematchBy; // uid or ''
  final String rematchMatchId;
  final int whiteDelta, blackDelta;

  const OnlineMatch({
    required this.id,
    this.code = '',
    this.whiteUid = '',
    this.blackUid = '',
    this.whiteName = 'White',
    this.blackName = 'Black',
    this.whiteRating = 1200,
    this.blackRating = 1200,
    this.baseMs = 0,
    this.incMs = 0,
    this.whiteMs = 0,
    this.blackMs = 0,
    this.lastMoveAtMs = 0,
    this.status = 'waiting',
    this.result = '*',
    this.termination = '',
    this.fen = '',
    this.moves = const [],
    this.drawOfferBy = '',
    this.rematchBy = '',
    this.rematchMatchId = '',
    this.whiteDelta = 0,
    this.blackDelta = 0,
  });

  int colorOf(String uid) => uid == whiteUid ? 0 : (uid == blackUid ? 1 : -1);

  factory OnlineMatch.fromMap(String id, Map<String, dynamic> m) {
    int ts(dynamic v) {
      if (v == null) return 0;
      try {
        return (v as dynamic).millisecondsSinceEpoch as int;
      } catch (_) {
        return (v as num?)?.toInt() ?? 0;
      }
    }

    return OnlineMatch(
      id: id,
      code: (m['code'] as String?) ?? '',
      whiteUid: (m['whiteUid'] as String?) ?? '',
      blackUid: (m['blackUid'] as String?) ?? '',
      whiteName: (m['whiteName'] as String?) ?? 'White',
      blackName: (m['blackName'] as String?) ?? 'Black',
      whiteRating: (m['whiteRating'] as num?)?.toInt() ?? 1200,
      blackRating: (m['blackRating'] as num?)?.toInt() ?? 1200,
      baseMs: (m['baseMs'] as num?)?.toInt() ?? 0,
      incMs: (m['incMs'] as num?)?.toInt() ?? 0,
      whiteMs: (m['whiteMs'] as num?)?.toInt() ?? 0,
      blackMs: (m['blackMs'] as num?)?.toInt() ?? 0,
      lastMoveAtMs: ts(m['lastMoveAt']),
      status: (m['status'] as String?) ?? 'waiting',
      result: (m['result'] as String?) ?? '*',
      termination: (m['termination'] as String?) ?? '',
      fen: (m['fen'] as String?) ?? '',
      moves: ((m['moves'] as List?) ?? const []).cast<String>(),
      drawOfferBy: (m['drawOfferBy'] as String?) ?? '',
      rematchBy: (m['rematchBy'] as String?) ?? '',
      rematchMatchId: (m['rematchMatchId'] as String?) ?? '',
      whiteDelta: (m['whiteDelta'] as num?)?.toInt() ?? 0,
      blackDelta: (m['blackDelta'] as num?)?.toInt() ?? 0,
    );
  }
}
