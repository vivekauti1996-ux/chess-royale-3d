import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models/models.dart';
import '../controllers/game_config.dart';
import '../screens/game_screen.dart';
import '../screens/history_screen.dart';
import '../screens/home_screen.dart';
import '../screens/learn_screen.dart';
import '../screens/online_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/puzzle_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/setup_screen.dart';
import '../screens/splash_screen.dart';

CustomTransitionPage<void> _fade(GoRouterState s, Widget child) => CustomTransitionPage<void>(
      key: s.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 320),
      transitionsBuilder: (context, anim, sec, c) => FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 0.03), end: Offset.zero).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
          child: c,
        ),
      ),
    );

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', pageBuilder: (c, s) => _fade(s, const SplashScreen())),
      GoRoute(path: '/home', pageBuilder: (c, s) => _fade(s, const HomeScreen())),
      GoRoute(path: '/setup/:mode', pageBuilder: (c, s) => _fade(s, SetupScreen(mode: s.pathParameters['mode'] ?? 'ai'))),
      GoRoute(path: '/game', pageBuilder: (c, s) => _fade(s, GameScreen(config: s.extra as GameConfig))),
      GoRoute(path: '/puzzles', pageBuilder: (c, s) => _fade(s, const PuzzleListScreen())),
      GoRoute(path: '/puzzle', pageBuilder: (c, s) {
        final args = s.extra as PuzzleArgs;
        return _fade(s, PuzzleScreen(args: args));
      }),
      GoRoute(path: '/learn', pageBuilder: (c, s) => _fade(s, const LearnScreen())),
      GoRoute(path: '/lesson/:id', pageBuilder: (c, s) => _fade(s, LessonScreen(lessonId: s.pathParameters['id']!))),
      GoRoute(path: '/history', pageBuilder: (c, s) => _fade(s, const HistoryScreen())),
      GoRoute(path: '/replay', pageBuilder: (c, s) => _fade(s, ReplayScreen(record: s.extra as GameRecord))),
      GoRoute(path: '/profile', pageBuilder: (c, s) => _fade(s, const ProfileScreen())),
      GoRoute(path: '/settings', pageBuilder: (c, s) => _fade(s, const SettingsScreen())),
      GoRoute(path: '/online', pageBuilder: (c, s) => _fade(s, OnlineScreen(openMatchId: s.extra is String ? s.extra as String : null))),
    ],
  );
});
