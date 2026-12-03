import '../models/models.dart';

// Icon names are mapped to const Icons.* in the UI (keeps the data layer Flutter-free and icon tree-shaking working).
const List<AchievementDef> kAchievements = [
  AchievementDef('first_win', 'First Victory', 'Win your first game.', 'emoji_events'),
  AchievementDef('ten_games', 'Dedicated Player', 'Play 10 games.', 'sports_esports'),
  AchievementDef('streak3', 'On Fire', 'Win 3 games in a row.', 'local_fire_department'),
  AchievementDef('streak5', 'Unstoppable', 'Win 5 games in a row.', 'bolt'),
  AchievementDef('beat_hard', 'Giant Slayer', 'Beat the Hard AI level or higher.', 'shield'),
  AchievementDef('beat_gm', 'Grandmaster Slayer', 'Beat the Grandmaster AI.', 'diamond'),
  AchievementDef('quick_mate', 'Lightning Strike', 'Checkmate in 20 moves or fewer.', 'flash_on'),
  AchievementDef('marathon', 'Marathon', 'Finish a game of 60+ moves.', 'directions_run'),
  AchievementDef('promotion', 'Coronation', 'Promote a pawn.', 'workspace_premium'),
  AchievementDef('castle', 'Safe Harbour', 'Castle in a game.', 'castle'),
  AchievementDef('puzzle10', 'Puzzle Solver', 'Solve 10 puzzles.', 'extension'),
  AchievementDef('daily3', 'Daily Habit', 'Solve 3 daily challenges.', 'today'),
  AchievementDef('rating1400', 'Rising Star', 'Reach a rating of 1400.', 'trending_up'),
  AchievementDef('rating1600', 'Club Champion', 'Reach a rating of 1600.', 'military_tech'),
  AchievementDef('learner', 'Student of the Game', 'Complete a lesson.', 'school'),
];
