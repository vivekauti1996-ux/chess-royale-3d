import 'dart:convert';

class UserProfile {
  final String id;
  final String name;
  final int avatar; // index into avatar palette
  final int rating;
  final int bestRating;
  final int xp;
  final String? firebaseUid;
  final int createdAt;
  const UserProfile({
    required this.id,
    required this.name,
    this.avatar = 0,
    this.rating = 1200,
    this.bestRating = 1200,
    this.xp = 0,
    this.firebaseUid,
    required this.createdAt,
  });

  /// Level grows with XP: 100 XP for level 2, then +60 per level.
  int get level {
    var l = 1;
    var need = 100;
    var x = xp;
    while (x >= need) {
      x -= need;
      l++;
      need += 60;
    }
    return l;
  }

  double get levelProgress {
    var need = 100;
    var x = xp;
    while (x >= need) {
      x -= need;
      need += 60;
    }
    return x / need;
  }

  UserProfile copyWith({String? name, int? avatar, int? rating, int? bestRating, int? xp, String? firebaseUid}) =>
      UserProfile(
        id: id,
        name: name ?? this.name,
        avatar: avatar ?? this.avatar,
        rating: rating ?? this.rating,
        bestRating: bestRating ?? this.bestRating,
        xp: xp ?? this.xp,
        firebaseUid: firebaseUid ?? this.firebaseUid,
        createdAt: createdAt,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'avatar': avatar,
        'rating': rating,
        'best_rating': bestRating,
        'xp': xp,
        'firebase_uid': firebaseUid,
        'created_at': createdAt,
      };

  factory UserProfile.fromMap(Map<String, Object?> m) => UserProfile(
        id: m['id'] as String,
        name: m['name'] as String,
        avatar: (m['avatar'] as int?) ?? 0,
        rating: (m['rating'] as int?) ?? 1200,
        bestRating: (m['best_rating'] as int?) ?? 1200,
        xp: (m['xp'] as int?) ?? 0,
        firebaseUid: m['firebase_uid'] as String?,
        createdAt: (m['created_at'] as int?) ?? 0,
      );
}

enum GameMode { ai, local, online, puzzle }

class GameRecord {
  final String id;
  final GameMode mode;
  final String whiteName;
  final String blackName;
  final int userColor; // 0 white, 1 black, -1 = both (local)
  final String result; // 1-0, 0-1, 1/2-1/2
  final String termination;
  final int startedAt;
  final int durationSec;
  final String pgn;
  final String opening;
  final String aiLevel;
  final int ratingBefore;
  final int ratingAfter;
  final int plies;
  final bool synced;
  const GameRecord({
    required this.id,
    required this.mode,
    required this.whiteName,
    required this.blackName,
    required this.userColor,
    required this.result,
    required this.termination,
    required this.startedAt,
    required this.durationSec,
    required this.pgn,
    this.opening = '',
    this.aiLevel = '',
    this.ratingBefore = 0,
    this.ratingAfter = 0,
    this.plies = 0,
    this.synced = false,
  });

  /// 1 win, 0 draw, -1 loss from the user's perspective (null for local games).
  int? get outcomeForUser {
    if (userColor < 0) return null;
    if (result == '1/2-1/2') return 0;
    final whiteWon = result == '1-0';
    return (whiteWon == (userColor == 0)) ? 1 : -1;
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'mode': mode.name,
        'white_name': whiteName,
        'black_name': blackName,
        'user_color': userColor,
        'result': result,
        'termination': termination,
        'started_at': startedAt,
        'duration_sec': durationSec,
        'pgn': pgn,
        'opening': opening,
        'ai_level': aiLevel,
        'rating_before': ratingBefore,
        'rating_after': ratingAfter,
        'plies': plies,
        'synced': synced ? 1 : 0,
      };

  factory GameRecord.fromMap(Map<String, Object?> m) => GameRecord(
        id: m['id'] as String,
        mode: GameMode.values.firstWhere((e) => e.name == m['mode'], orElse: () => GameMode.local),
        whiteName: m['white_name'] as String,
        blackName: m['black_name'] as String,
        userColor: m['user_color'] as int,
        result: m['result'] as String,
        termination: (m['termination'] as String?) ?? '',
        startedAt: m['started_at'] as int,
        durationSec: (m['duration_sec'] as int?) ?? 0,
        pgn: (m['pgn'] as String?) ?? '',
        opening: (m['opening'] as String?) ?? '',
        aiLevel: (m['ai_level'] as String?) ?? '',
        ratingBefore: (m['rating_before'] as int?) ?? 0,
        ratingAfter: (m['rating_after'] as int?) ?? 0,
        plies: (m['plies'] as int?) ?? 0,
        synced: ((m['synced'] as int?) ?? 0) == 1,
      );
}

class MoveRow {
  final String gameId;
  final int ply;
  final String san;
  final String uci;
  final String fenAfter;
  final int timeMs;
  const MoveRow({
    required this.gameId,
    required this.ply,
    required this.san,
    required this.uci,
    required this.fenAfter,
    this.timeMs = 0,
  });
  Map<String, Object?> toMap() => {
        'game_id': gameId,
        'ply': ply,
        'san': san,
        'uci': uci,
        'fen_after': fenAfter,
        'time_ms': timeMs,
      };
  factory MoveRow.fromMap(Map<String, Object?> m) => MoveRow(
        gameId: m['game_id'] as String,
        ply: m['ply'] as int,
        san: m['san'] as String,
        uci: m['uci'] as String,
        fenAfter: m['fen_after'] as String,
        timeMs: (m['time_ms'] as int?) ?? 0,
      );
}

class RatingPoint {
  final int ts;
  final int rating;
  const RatingPoint(this.ts, this.rating);
}

class Friend {
  final String id;
  final String name;
  final String? uid;
  final int rating;
  const Friend({required this.id, required this.name, this.uid, this.rating = 1200});
  Map<String, Object?> toMap() => {'id': id, 'name': name, 'uid': uid, 'rating': rating};
  factory Friend.fromMap(Map<String, Object?> m) => Friend(
        id: m['id'] as String,
        name: m['name'] as String,
        uid: m['uid'] as String?,
        rating: (m['rating'] as int?) ?? 1200,
      );
}

class OnlineMatchRow {
  final String id;
  final String whiteUid;
  final String blackUid;
  final String status; // waiting, active, finished
  final String result;
  final String fen;
  final int updatedAt;
  const OnlineMatchRow({
    required this.id,
    required this.whiteUid,
    required this.blackUid,
    required this.status,
    this.result = '*',
    this.fen = '',
    this.updatedAt = 0,
  });
  Map<String, Object?> toMap() => {
        'id': id,
        'white_uid': whiteUid,
        'black_uid': blackUid,
        'status': status,
        'result': result,
        'fen': fen,
        'updated_at': updatedAt,
      };
  factory OnlineMatchRow.fromMap(Map<String, Object?> m) => OnlineMatchRow(
        id: m['id'] as String,
        whiteUid: (m['white_uid'] as String?) ?? '',
        blackUid: (m['black_uid'] as String?) ?? '',
        status: (m['status'] as String?) ?? 'waiting',
        result: (m['result'] as String?) ?? '*',
        fen: (m['fen'] as String?) ?? '',
        updatedAt: (m['updated_at'] as int?) ?? 0,
      );
}

enum PuzzleTheme { mateIn1, mateIn2, fork, pin, skewer, discovered, endgame }

String puzzleThemeLabel(PuzzleTheme t) {
  switch (t) {
    case PuzzleTheme.mateIn1:
      return 'Checkmate in one';
    case PuzzleTheme.mateIn2:
      return 'Checkmate in two';
    case PuzzleTheme.fork:
      return 'Fork';
    case PuzzleTheme.pin:
      return 'Pin';
    case PuzzleTheme.skewer:
      return 'Skewer';
    case PuzzleTheme.discovered:
      return 'Discovered attack';
    case PuzzleTheme.endgame:
      return 'Endgame';
  }
}

class Puzzle {
  final String id;
  final String title;
  final PuzzleTheme theme;
  final String fen;

  /// Alternating moves, starting with the solver: [solver, reply, solver, ...].
  final List<String> solution;

  /// Other first moves that are accepted as equally good.
  final List<String> alts;
  final int rating;
  final String hint;
  const Puzzle({
    required this.id,
    required this.title,
    required this.theme,
    required this.fen,
    required this.solution,
    this.alts = const [],
    this.rating = 1000,
    this.hint = '',
  });
}

class AchievementDef {
  final String id;
  final String title;
  final String description;
  final String icon; // name resolved to a const Icons.* in the UI
  const AchievementDef(this.id, this.title, this.description, this.icon);
}

class UnlockedAchievement {
  final String id;
  final int unlockedAt;
  const UnlockedAchievement(this.id, this.unlockedAt);
}

String encodeJson(Object o) => jsonEncode(o);
dynamic decodeJson(String s) => jsonDecode(s);
