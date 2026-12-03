import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

import '../../data/models/settings.dart';

enum Sfx { move, capture, check, checkmate, castle, promote, click, victory, defeat, illegal }

/// Sound effects + background music with independent volume and mute.
class AudioService {
  final Map<Sfx, AudioPlayer> _players = {};
  AudioPlayer? _music;
  bool _musicPlaying = false;

  Future<void> sfx(Sfx s, AppSettings st) async {
    if (st.haptics) {
      switch (s) {
        case Sfx.capture:
        case Sfx.check:
          HapticFeedback.mediumImpact();
          break;
        case Sfx.checkmate:
        case Sfx.victory:
        case Sfx.defeat:
          HapticFeedback.heavyImpact();
          break;
        case Sfx.illegal:
          HapticFeedback.vibrate();
          break;
        default:
          HapticFeedback.selectionClick();
      }
    }
    if (st.muted || st.sfxVolume <= 0.001) return;
    try {
      final p = _players.putIfAbsent(s, () {
        final pl = AudioPlayer();
        pl.setPlayerMode(PlayerMode.lowLatency);
        return pl;
      });
      await p.play(AssetSource('sounds/${s.name}.wav'), volume: st.sfxVolume);
    } catch (_) {
      // Audio is non-critical; never crash the game because of it.
    }
  }

  Future<void> syncMusic(AppSettings st) async {
    try {
      final shouldPlay = !st.muted && st.musicVolume > 0.001;
      if (shouldPlay) {
        _music ??= AudioPlayer();
        await _music!.setReleaseMode(ReleaseMode.loop);
        await _music!.setVolume(st.musicVolume);
        if (!_musicPlaying) {
          await _music!.play(AssetSource('sounds/music.wav'), volume: st.musicVolume);
          _musicPlaying = true;
        }
      } else if (_musicPlaying) {
        await _music?.pause();
        _musicPlaying = false;
      }
    } catch (_) {}
  }

  Future<void> pauseMusic() async {
    try {
      if (_musicPlaying) await _music?.pause();
      _musicPlaying = false;
    } catch (_) {}
  }

  Future<void> dispose() async {
    for (final p in _players.values) {
      await p.dispose();
    }
    await _music?.dispose();
  }
}
