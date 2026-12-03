import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'data/local/app_database.dart';
import 'data/repositories/repositories.dart';
import 'presentation/controllers/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Color(0xFF101116),
  ));
  FlutterError.onError = (d) {
    FlutterError.presentError(d);
  };
  final prefs = await SharedPreferences.getInstance();
  final db = AppDatabase();
  final profile = await ProfileRepository(db).loadOrCreate();
  runApp(ProviderScope(
    overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      databaseProvider.overrideWithValue(db),
      initialProfileProvider.overrideWithValue(profile),
    ],
    child: const ChessRoyaleApp(),
  ));
}
