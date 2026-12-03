import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../ai/ai_service.dart';
import '../../core/services/audio_service.dart';
import '../../data/local/app_database.dart';
import '../../data/models/models.dart';
import '../../data/models/settings.dart';
import '../../data/repositories/repositories.dart';
import '../../online/online_service.dart';

final sharedPrefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError());
final initialProfileProvider = Provider<UserProfile>((ref) => throw UnimplementedError());

final databaseProvider = Provider<AppDatabase>((ref) => AppDatabase());
final profileRepoProvider = Provider((ref) => ProfileRepository(ref.watch(databaseProvider)));
final gameRepoProvider = Provider((ref) => GameRepository(ref.watch(databaseProvider)));
final achievementRepoProvider = Provider((ref) => AchievementRepository(ref.watch(databaseProvider)));
final puzzleRepoProvider = Provider((ref) => PuzzleRepository(ref.watch(databaseProvider)));
final friendRepoProvider = Provider((ref) => FriendRepository(ref.watch(databaseProvider)));

final aiServiceProvider = Provider<AiService>((ref) {
  final s = AiService();
  ref.onDispose(s.dispose);
  return s;
});

final onlineServiceProvider = Provider<OnlineService>((ref) => OnlineService());

final audioProvider = Provider<AudioService>((ref) {
  final a = AudioService();
  ref.onDispose(a.dispose);
  return a;
});

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() => AppSettings.load(ref.watch(sharedPrefsProvider));

  Future<void> update(AppSettings Function(AppSettings) f) async {
    state = f(state);
    await state.save(ref.read(sharedPrefsProvider));
    ref.read(audioProvider).syncMusic(state);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);

class ProfileNotifier extends Notifier<UserProfile> {
  @override
  UserProfile build() => ref.watch(initialProfileProvider);

  Future<void> set(UserProfile p) async {
    state = p;
    await ref.read(profileRepoProvider).save(p);
  }
}

final profileProvider = NotifierProvider<ProfileNotifier, UserProfile>(ProfileNotifier.new);

/// Bumps whenever game/puzzle data changes so dashboards refresh.
final dataVersionProvider = StateProvider<int>((ref) => 0);

final statsProvider = FutureProvider.autoDispose<PlayerStats>((ref) async {
  ref.watch(dataVersionProvider);
  final profile = ref.watch(profileProvider);
  return ref.read(gameRepoProvider).stats(profile);
});

final gamesProvider = FutureProvider.autoDispose<List<GameRecord>>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.read(gameRepoProvider).all();
});

final achievementsProvider = FutureProvider.autoDispose<List<UnlockedAchievement>>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.read(achievementRepoProvider).unlocked();
});

final puzzleProgressProvider = FutureProvider.autoDispose<Map<String, bool>>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.read(puzzleRepoProvider).solved();
});

final activeGameProvider = FutureProvider.autoDispose<String?>((ref) async {
  ref.watch(dataVersionProvider);
  return ref.read(databaseProvider).loadActiveGame();
});
