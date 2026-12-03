import 'package:shared_preferences/shared_preferences.dart';

/// User-configurable options persisted with SharedPreferences.
class AppSettings {
  final int boardTheme;
  final int pieceTheme;
  final int background;
  final bool darkMode;
  final double sfxVolume;
  final double musicVolume;
  final bool muted;
  final double animSpeed; // 0.5 slow .. 2.0 fast
  final int cameraPreset; // 0 low, 1 standard, 2 high, 3 top-down
  final int quality; // 0 auto, 1 high, 2 medium, 3 low, 4 2D fallback
  final bool showLegalMoves;
  final bool showCoordinates;
  final bool autoQueen;
  final bool haptics;
  final bool notifications;
  final int customLight; // 0 = theme default (ARGB int otherwise)
  final int customDark;
  const AppSettings({
    this.boardTheme = 0,
    this.pieceTheme = 0,
    this.background = 0,
    this.darkMode = true,
    this.sfxVolume = 0.8,
    this.musicVolume = 0.35,
    this.muted = false,
    this.animSpeed = 1.0,
    this.cameraPreset = 1,
    this.quality = 0,
    this.showLegalMoves = true,
    this.showCoordinates = true,
    this.autoQueen = false,
    this.haptics = true,
    this.notifications = true,
    this.customLight = 0,
    this.customDark = 0,
  });

  AppSettings copyWith({
    int? boardTheme,
    int? pieceTheme,
    int? background,
    bool? darkMode,
    double? sfxVolume,
    double? musicVolume,
    bool? muted,
    double? animSpeed,
    int? cameraPreset,
    int? quality,
    bool? showLegalMoves,
    bool? showCoordinates,
    bool? autoQueen,
    bool? haptics,
    bool? notifications,
    int? customLight,
    int? customDark,
  }) =>
      AppSettings(
        boardTheme: boardTheme ?? this.boardTheme,
        pieceTheme: pieceTheme ?? this.pieceTheme,
        background: background ?? this.background,
        darkMode: darkMode ?? this.darkMode,
        sfxVolume: sfxVolume ?? this.sfxVolume,
        musicVolume: musicVolume ?? this.musicVolume,
        muted: muted ?? this.muted,
        animSpeed: animSpeed ?? this.animSpeed,
        cameraPreset: cameraPreset ?? this.cameraPreset,
        quality: quality ?? this.quality,
        showLegalMoves: showLegalMoves ?? this.showLegalMoves,
        showCoordinates: showCoordinates ?? this.showCoordinates,
        autoQueen: autoQueen ?? this.autoQueen,
        haptics: haptics ?? this.haptics,
        notifications: notifications ?? this.notifications,
        customLight: customLight ?? this.customLight,
        customDark: customDark ?? this.customDark,
      );

  static AppSettings load(SharedPreferences p) => AppSettings(
        boardTheme: p.getInt('boardTheme') ?? 0,
        pieceTheme: p.getInt('pieceTheme') ?? 0,
        background: p.getInt('background') ?? 0,
        darkMode: p.getBool('darkMode') ?? true,
        sfxVolume: p.getDouble('sfxVolume') ?? 0.8,
        musicVolume: p.getDouble('musicVolume') ?? 0.35,
        muted: p.getBool('muted') ?? false,
        animSpeed: p.getDouble('animSpeed') ?? 1.0,
        cameraPreset: p.getInt('cameraPreset') ?? 1,
        quality: p.getInt('quality') ?? 0,
        showLegalMoves: p.getBool('showLegalMoves') ?? true,
        showCoordinates: p.getBool('showCoordinates') ?? true,
        autoQueen: p.getBool('autoQueen') ?? false,
        haptics: p.getBool('haptics') ?? true,
        notifications: p.getBool('notifications') ?? true,
        customLight: p.getInt('customLight') ?? 0,
        customDark: p.getInt('customDark') ?? 0,
      );

  Future<void> save(SharedPreferences p) async {
    await p.setInt('boardTheme', boardTheme);
    await p.setInt('pieceTheme', pieceTheme);
    await p.setInt('background', background);
    await p.setBool('darkMode', darkMode);
    await p.setDouble('sfxVolume', sfxVolume);
    await p.setDouble('musicVolume', musicVolume);
    await p.setBool('muted', muted);
    await p.setDouble('animSpeed', animSpeed);
    await p.setInt('cameraPreset', cameraPreset);
    await p.setInt('quality', quality);
    await p.setBool('showLegalMoves', showLegalMoves);
    await p.setBool('showCoordinates', showCoordinates);
    await p.setBool('autoQueen', autoQueen);
    await p.setBool('haptics', haptics);
    await p.setBool('notifications', notifications);
    await p.setInt('customLight', customLight);
    await p.setInt('customDark', customDark);
  }
}
