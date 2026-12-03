import 'dart:math';

import '../local/app_database.dart';
import '../models/models.dart';
import '../static/achievements.dart';

class PlayerStats {
  final int played;
  final int wins;
  final int losses;
  final int draws;
  final int currentStreak;
  final int bestRating;
  final int rating;
  final double avgDurationSec;
  final List<MapEntry<String, int>> favoriteOpenings;
  final List<RatingPoint> ratingHistory;
  const PlayerStats({
    this.played = 0,
    this.wins = 0,
    this.losses = 0,
    this.draws = 0,
    this.currentStreak = 0,
    this.bestRating = 1200,
    this.rating = 1200,
    this.avgDurationSec = 0,
    this.favoriteOpenings = const [],
    this.ratingHistory = const [],
  });
  double get winPct => played == 0 ? 0 : wins * 100 / played;
}

class GameContext {
  final GameRecord record;
  final bool castled;
  final bool promoted;
  const GameContext(this.record, {this.castled = false, this.promoted = false});
}

class ProfileRepository {
  final AppDatabase db;
  ProfileRepository(this.db);

  Future<UserProfile> loadOrCreate() async {
    var p = await db.loadProfile();
    if (p == null) {
      final id = 'u${DateTime.now().microsecondsSinceEpoch}${Random().nextInt(9999)}';
      p = UserProfile(id: id, name: 'Player', createdAt: DateTime.now().millisecondsSinceEpoch);
      await db.saveProfile(p);
      await db.addRating(p.rating);
    }
    return p;
  }

  Future<UserProfile> save(UserProfile p) async {
    await db.saveProfile(p);
    return p;
  }

  /// Elo update against an opponent rating. [score] is 1, 0.5 or 0.
  static int eloDelta(int me, int opp, double score, int gamesPlayed) {
    final k = gamesPlayed < 30 ? 40.0 : 24.0;
    final expected = 1 / (1 + pow(10, (opp - me) / 400.0));
    return (k * (score - expected)).round();
  }
}

class GameRepository {
  final AppDatabase db;
  GameRepository(this.db);

  Future<void> save(GameRecord g, List<MoveRow> moves) => db.saveGame(g, moves);
  Future<List<GameRecord>> all({int? limit}) => db.games(limit: limit);
  Future<List<MoveRow>> moves(String id) => db.movesOf(id);
  Future<void> delete(String id) => db.deleteGame(id);

  Future<PlayerStats> stats(UserProfile profile) async {
    final games = (await db.games()).where((g) => g.userColor >= 0).toList();
    var w = 0, l = 0, d = 0, dur = 0;
    final openings = <String, int>{};
    for (final g in games) {
      final o = g.outcomeForUser;
      if (o == 1) w++;
      if (o == -1) l++;
      if (o == 0) d++;
      dur += g.durationSec;
      if (g.opening.isNotEmpty) openings[g.opening] = (openings[g.opening] ?? 0) + 1;
    }
    var streak = 0;
    for (final g in games) {
      if (g.outcomeForUser == 1) {
        streak++;
      } else {
        break;
      }
    }
    final fav = openings.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return PlayerStats(
      played: games.length,
      wins: w,
      losses: l,
      draws: d,
      currentStreak: streak,
      bestRating: profile.bestRating,
      rating: profile.rating,
      avgDurationSec: games.isEmpty ? 0 : dur / games.length,
      favoriteOpenings: fav.take(5).toList(),
      ratingHistory: await db.ratingHistory(),
    );
  }
}

class AchievementRepository {
  final AppDatabase db;
  AchievementRepository(this.db);

  Future<List<UnlockedAchievement>> unlocked() => db.unlocked();

  /// Evaluates all achievements; returns the newly unlocked definitions.
  Future<List<AchievementDef>> evaluate({
    GameContext? game,
    required PlayerStats stats,
    required int puzzlesSolved,
    int dailySolved = 0,
    bool lessonCompleted = false,
  }) async {
    final have = (await db.unlocked()).map((e) => e.id).toSet();
    final earned = <String>{};
    final g = game?.record;
    if (g != null) {
      final out = g.outcomeForUser;
      if (out == 1) {
        earned.add('first_win');
        if (g.termination == 'Checkmate' && g.plies <= 40 && g.plies.isOdd == (g.userColor == 0)) earned.add('quick_mate');
        final lvl = g.aiLevel;
        if (['Hard', 'Expert', 'Master', 'Grandmaster'].contains(lvl)) earned.add('beat_hard');
        if (lvl == 'Grandmaster') earned.add('beat_gm');
      }
      if (g.plies >= 120) earned.add('marathon');
      if (game!.castled) earned.add('castle');
      if (game.promoted) earned.add('promotion');
    }
    if (stats.played >= 10) earned.add('ten_games');
    if (stats.currentStreak >= 3) earned.add('streak3');
    if (stats.currentStreak >= 5) earned.add('streak5');
    if (stats.rating >= 1400) earned.add('rating1400');
    if (stats.rating >= 1600) earned.add('rating1600');
    if (puzzlesSolved >= 10) earned.add('puzzle10');
    if (dailySolved >= 3) earned.add('daily3');
    if (lessonCompleted) earned.add('learner');
    final fresh = <AchievementDef>[];
    for (final id in earned) {
      if (!have.contains(id)) {
        await db.unlock(id);
        fresh.add(kAchievements.firstWhere((a) => a.id == id));
      }
    }
    return fresh;
  }
}

class PuzzleRepository {
  final AppDatabase db;
  PuzzleRepository(this.db);
  Future<Map<String, bool>> solved() => db.puzzleSolved();
  Future<void> record(String id, {required bool solved}) => db.recordPuzzle(id, solved: solved);

  Future<int> dailySolvedCount() async {
    final v = await db.getKv('daily_solved_days');
    if (v == null || v.isEmpty) return 0;
    return v.split(',').length;
  }

  String todayKey() {
    final n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}';
  }

  Future<bool> dailyDoneToday() async {
    final v = await db.getKv('daily_solved_days') ?? '';
    return v.split(',').contains(todayKey());
  }

  Future<void> markDailyDone() async {
    final v = await db.getKv('daily_solved_days') ?? '';
    final days = v.isEmpty ? <String>[] : v.split(',');
    if (!days.contains(todayKey())) {
      days.add(todayKey());
      await db.setKv('daily_solved_days', days.join(','));
    }
  }

  Future<Set<String>> lessonsDone() async {
    final v = await db.getKv('lessons_done') ?? '';
    return v.isEmpty ? <String>{} : v.split(',').toSet();
  }

  Future<void> markLessonDone(String id) async {
    final s = await lessonsDone();
    s.add(id);
    await db.setKv('lessons_done', s.join(','));
  }
}

class FriendRepository {
  final AppDatabase db;
  FriendRepository(this.db);
  Future<List<Friend>> all() => db.friends();
  Future<void> save(Friend f) => db.saveFriend(f);
  Future<void> remove(String id) => db.removeFriend(id);
}
