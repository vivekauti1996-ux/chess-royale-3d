import '../../ai/ai_service.dart';
import '../../chess_engine/types.dart';
import '../../data/models/models.dart';

/// Immutable description of a game session. Equality is by [id] so the
/// Riverpod family keeps one controller per session.
class GameConfig {
  final String id;
  final GameMode mode;
  final int userColor; // 0 white, 1 black (ignored for local)
  final AiLevel level;
  final String whiteName;
  final String blackName;
  final int whiteRating;
  final int blackRating;
  final int clockMs; // 0 = untimed
  final int incrementMs;
  final bool allowUndo;
  final bool autoFlip; // local mode: rotate the board after every move
  final String initialFen;
  final String onlineMatchId;
  final List<String> initialMoves; // used to restore a saved game
  final int initialWhiteMs;
  final int initialBlackMs;

  const GameConfig({
    required this.id,
    required this.mode,
    this.userColor = 0,
    this.level = AiLevel.medium,
    this.whiteName = 'White',
    this.blackName = 'Black',
    this.whiteRating = 1200,
    this.blackRating = 1200,
    this.clockMs = 0,
    this.incrementMs = 0,
    this.allowUndo = true,
    this.autoFlip = false,
    this.initialFen = startFen,
    this.onlineMatchId = '',
    this.initialMoves = const [],
    this.initialWhiteMs = 0,
    this.initialBlackMs = 0,
  });

  GameConfig copyWith({List<String>? initialMoves, int? initialWhiteMs, int? initialBlackMs}) => GameConfig(
        id: id,
        mode: mode,
        userColor: userColor,
        level: level,
        whiteName: whiteName,
        blackName: blackName,
        whiteRating: whiteRating,
        blackRating: blackRating,
        clockMs: clockMs,
        incrementMs: incrementMs,
        allowUndo: allowUndo,
        autoFlip: autoFlip,
        initialFen: initialFen,
        onlineMatchId: onlineMatchId,
        initialMoves: initialMoves ?? this.initialMoves,
        initialWhiteMs: initialWhiteMs ?? this.initialWhiteMs,
        initialBlackMs: initialBlackMs ?? this.initialBlackMs,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'mode': mode.name,
        'userColor': userColor,
        'level': level.name,
        'whiteName': whiteName,
        'blackName': blackName,
        'whiteRating': whiteRating,
        'blackRating': blackRating,
        'clockMs': clockMs,
        'incrementMs': incrementMs,
        'allowUndo': allowUndo,
        'autoFlip': autoFlip,
        'initialFen': initialFen,
        'onlineMatchId': onlineMatchId,
        'initialMoves': initialMoves,
        'initialWhiteMs': initialWhiteMs,
        'initialBlackMs': initialBlackMs,
      };

  factory GameConfig.fromJson(Map<String, dynamic> j) => GameConfig(
        id: j['id'] as String,
        mode: GameMode.values.firstWhere((e) => e.name == j['mode'], orElse: () => GameMode.local),
        userColor: (j['userColor'] as num?)?.toInt() ?? 0,
        level: AiLevel.values.firstWhere((e) => e.name == j['level'], orElse: () => AiLevel.medium),
        whiteName: (j['whiteName'] as String?) ?? 'White',
        blackName: (j['blackName'] as String?) ?? 'Black',
        whiteRating: (j['whiteRating'] as num?)?.toInt() ?? 1200,
        blackRating: (j['blackRating'] as num?)?.toInt() ?? 1200,
        clockMs: (j['clockMs'] as num?)?.toInt() ?? 0,
        incrementMs: (j['incrementMs'] as num?)?.toInt() ?? 0,
        allowUndo: (j['allowUndo'] as bool?) ?? true,
        autoFlip: (j['autoFlip'] as bool?) ?? false,
        initialFen: (j['initialFen'] as String?) ?? startFen,
        onlineMatchId: (j['onlineMatchId'] as String?) ?? '',
        initialMoves: ((j['initialMoves'] as List?) ?? const []).cast<String>(),
        initialWhiteMs: (j['initialWhiteMs'] as num?)?.toInt() ?? 0,
        initialBlackMs: (j['initialBlackMs'] as num?)?.toInt() ?? 0,
      );

  @override
  bool operator ==(Object other) => other is GameConfig && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Shown after a game finishes.
class GameSummary {
  final String resultText; // e.g. "You won"
  final String detail; // e.g. "Checkmate"
  final bool userWon;
  final bool draw;
  final int ratingDelta;
  final int newRating;
  final List<AchievementDef> achievements;
  const GameSummary({
    required this.resultText,
    required this.detail,
    required this.userWon,
    required this.draw,
    this.ratingDelta = 0,
    this.newRating = 0,
    this.achievements = const [],
  });
}
