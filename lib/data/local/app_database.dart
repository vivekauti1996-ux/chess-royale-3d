import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';

/// SQLite persistence (offline-first). Tables: profiles, games, moves,
/// puzzle_progress, achievements, ratings, friends, online_matches, active_game.
class AppDatabase {
  Database? _db;

  Future<Database> get db async {
    _db ??= await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final path = p.join(await getDatabasesPath(), 'chess_royale.db');
    return openDatabase(
      path,
      version: 1,
      onCreate: (d, v) async {
        await d.execute('''CREATE TABLE profiles(
          id TEXT PRIMARY KEY, name TEXT NOT NULL, avatar INTEGER, rating INTEGER,
          best_rating INTEGER, xp INTEGER, firebase_uid TEXT, created_at INTEGER)''');
        await d.execute('''CREATE TABLE games(
          id TEXT PRIMARY KEY, mode TEXT, white_name TEXT, black_name TEXT, user_color INTEGER,
          result TEXT, termination TEXT, started_at INTEGER, duration_sec INTEGER, pgn TEXT,
          opening TEXT, ai_level TEXT, rating_before INTEGER, rating_after INTEGER,
          plies INTEGER, synced INTEGER DEFAULT 0)''');
        await d.execute('''CREATE TABLE moves(
          game_id TEXT, ply INTEGER, san TEXT, uci TEXT, fen_after TEXT, time_ms INTEGER,
          PRIMARY KEY(game_id, ply))''');
        await d.execute('''CREATE TABLE puzzle_progress(
          puzzle_id TEXT PRIMARY KEY, solved INTEGER, attempts INTEGER, solved_at INTEGER)''');
        await d.execute('''CREATE TABLE achievements(id TEXT PRIMARY KEY, unlocked_at INTEGER)''');
        await d.execute('''CREATE TABLE ratings(ts INTEGER, rating INTEGER)''');
        await d.execute('''CREATE TABLE friends(
          id TEXT PRIMARY KEY, name TEXT, uid TEXT, rating INTEGER)''');
        await d.execute('''CREATE TABLE online_matches(
          id TEXT PRIMARY KEY, white_uid TEXT, black_uid TEXT, status TEXT, result TEXT,
          fen TEXT, updated_at INTEGER)''');
        await d.execute('''CREATE TABLE active_game(id INTEGER PRIMARY KEY, json TEXT)''');
        await d.execute('''CREATE TABLE kv(k TEXT PRIMARY KEY, v TEXT)''');
      },
    );
  }

  // ---- profile ----
  Future<UserProfile?> loadProfile() async {
    final d = await db;
    final rows = await d.query('profiles', limit: 1);
    return rows.isEmpty ? null : UserProfile.fromMap(rows.first);
  }

  Future<void> saveProfile(UserProfile pr) async {
    final d = await db;
    await d.insert('profiles', pr.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---- games ----
  Future<void> saveGame(GameRecord g, List<MoveRow> moves) async {
    final d = await db;
    await d.transaction((txn) async {
      await txn.insert('games', g.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.delete('moves', where: 'game_id = ?', whereArgs: [g.id]);
      final batch = txn.batch();
      for (final m in moves) {
        batch.insert('moves', m.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<GameRecord>> games({int? limit, GameMode? mode}) async {
    final d = await db;
    final rows = await d.query('games',
        where: mode == null ? null : 'mode = ?',
        whereArgs: mode == null ? null : [mode.name],
        orderBy: 'started_at DESC',
        limit: limit);
    return rows.map(GameRecord.fromMap).toList();
  }

  Future<List<MoveRow>> movesOf(String gameId) async {
    final d = await db;
    final rows = await d.query('moves', where: 'game_id = ?', whereArgs: [gameId], orderBy: 'ply ASC');
    return rows.map(MoveRow.fromMap).toList();
  }

  Future<void> deleteGame(String id) async {
    final d = await db;
    await d.delete('games', where: 'id = ?', whereArgs: [id]);
    await d.delete('moves', where: 'game_id = ?', whereArgs: [id]);
  }

  Future<List<GameRecord>> unsyncedGames() async {
    final d = await db;
    final rows = await d.query('games', where: 'synced = 0');
    return rows.map(GameRecord.fromMap).toList();
  }

  Future<void> markSynced(String id) async {
    final d = await db;
    await d.update('games', {'synced': 1}, where: 'id = ?', whereArgs: [id]);
  }

  // ---- ratings ----
  Future<void> addRating(int rating) async {
    final d = await db;
    await d.insert('ratings', {'ts': DateTime.now().millisecondsSinceEpoch, 'rating': rating});
  }

  Future<List<RatingPoint>> ratingHistory() async {
    final d = await db;
    final rows = await d.query('ratings', orderBy: 'ts ASC');
    return rows.map((r) => RatingPoint(r['ts'] as int, r['rating'] as int)).toList();
  }

  // ---- puzzles ----
  Future<Map<String, bool>> puzzleSolved() async {
    final d = await db;
    final rows = await d.query('puzzle_progress');
    return {for (final r in rows) r['puzzle_id'] as String: (r['solved'] as int) == 1};
  }

  Future<void> recordPuzzle(String id, {required bool solved}) async {
    final d = await db;
    final rows = await d.query('puzzle_progress', where: 'puzzle_id = ?', whereArgs: [id]);
    final attempts = rows.isEmpty ? 1 : (rows.first['attempts'] as int) + 1;
    final wasSolved = rows.isNotEmpty && (rows.first['solved'] as int) == 1;
    await d.insert(
        'puzzle_progress',
        {
          'puzzle_id': id,
          'solved': (solved || wasSolved) ? 1 : 0,
          'attempts': attempts,
          'solved_at': solved ? DateTime.now().millisecondsSinceEpoch : (rows.isEmpty ? 0 : rows.first['solved_at']),
        },
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ---- achievements ----
  Future<List<UnlockedAchievement>> unlocked() async {
    final d = await db;
    final rows = await d.query('achievements');
    return rows.map((r) => UnlockedAchievement(r['id'] as String, r['unlocked_at'] as int)).toList();
  }

  Future<void> unlock(String id) async {
    final d = await db;
    await d.insert('achievements', {'id': id, 'unlocked_at': DateTime.now().millisecondsSinceEpoch},
        conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  // ---- friends ----
  Future<List<Friend>> friends() async {
    final d = await db;
    return (await d.query('friends', orderBy: 'name')).map(Friend.fromMap).toList();
  }

  Future<void> saveFriend(Friend f) async {
    final d = await db;
    await d.insert('friends', f.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> removeFriend(String id) async {
    final d = await db;
    await d.delete('friends', where: 'id = ?', whereArgs: [id]);
  }

  // ---- online matches cache ----
  Future<void> cacheMatch(OnlineMatchRow m) async {
    final d = await db;
    await d.insert('online_matches', m.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<OnlineMatchRow>> cachedMatches() async {
    final d = await db;
    return (await d.query('online_matches', orderBy: 'updated_at DESC', limit: 30))
        .map(OnlineMatchRow.fromMap)
        .toList();
  }

  // ---- active game (restore after app kill) ----
  Future<void> saveActiveGame(String json) async {
    final d = await db;
    await d.insert('active_game', {'id': 1, 'json': json}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> loadActiveGame() async {
    final d = await db;
    final rows = await d.query('active_game', where: 'id = 1');
    return rows.isEmpty ? null : rows.first['json'] as String;
  }

  Future<void> clearActiveGame() async {
    final d = await db;
    await d.delete('active_game');
  }

  // ---- key-value ----
  Future<String?> getKv(String k) async {
    final d = await db;
    final rows = await d.query('kv', where: 'k = ?', whereArgs: [k]);
    return rows.isEmpty ? null : rows.first['v'] as String;
  }

  Future<void> setKv(String k, String v) async {
    final d = await db;
    await d.insert('kv', {'k': k, 'v': v}, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
