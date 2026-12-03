import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'presentation/controllers/providers.dart';
import 'presentation/router/app_router.dart';

class ChessRoyaleApp extends ConsumerStatefulWidget {
  const ChessRoyaleApp({super.key});

  @override
  ConsumerState<ChessRoyaleApp> createState() => _ChessRoyaleAppState();
}

class _ChessRoyaleAppState extends ConsumerState<ChessRoyaleApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Start music after the first frame; Firebase is initialised lazily and never blocks launch.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(audioProvider).syncMusic(ref.read(settingsProvider));
      _initOnline();
    });
  }

  Future<void> _initOnline() async {
    final online = ref.read(onlineServiceProvider);
    await online.init();
    if (online.available) {
      online.registerPushToken();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final audio = ref.read(audioProvider);
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      audio.pauseMusic();
    } else if (state == AppLifecycleState.resumed) {
      audio.syncMusic(ref.read(settingsProvider));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    return MaterialApp.router(
      title: 'CHESS ROYALE 3D',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.darkMode ? ThemeMode.dark : ThemeMode.light,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
