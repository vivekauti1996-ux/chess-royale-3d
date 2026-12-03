import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/audio_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/royal_widgets.dart';
import '../controllers/providers.dart';
import '../widgets/board/board_themes.dart';

const List<Color> _swatches = [
  Color(0xFFF7F2E8), Color(0xFFF0D8B0), Color(0xFFFBEBC0), Color(0xFFD5DAE4), Color(0xFFE6F1FF), Color(0xFFDDE8D2),
  Color(0xFF2B2D36), Color(0xFF6B4328), Color(0xFFB8893A), Color(0xFF174D40), Color(0xFF3B4C8C), Color(0xFF7A2C46), Color(0xFF0B0F1E),
];

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final ai = ref.read(aiServiceProvider);
    final online = ref.read(onlineServiceProvider);
    void click() => ref.read(audioProvider).sfx(Sfx.click, s);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('SETTINGS')),
      body: RoyalBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 60, 16, 30),
            children: [
              const SectionTitle('Board'),
              SizedBox(
                height: 112,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: kBoardThemes.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, i) => _BoardSwatch(
                    theme: kBoardThemes[i],
                    selected: s.boardTheme == i,
                    onTap: () {
                      click();
                      n.update((x) => x.copyWith(boardTheme: i, customLight: 0, customDark: 0));
                    },
                  ),
                ),
              ),
              const SizedBox(height: 10),
              GlassCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Custom board colours', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  const Text('Light squares', style: TextStyle(fontSize: 12)),
                  _palette(s.customLight, (c) => n.update((x) => x.copyWith(customLight: c))),
                  const SizedBox(height: 6),
                  const Text('Dark squares', style: TextStyle(fontSize: 12)),
                  _palette(s.customDark, (c) => n.update((x) => x.copyWith(customDark: c))),
                ]),
              ),
              const SectionTitle('Chess pieces'),
              SizedBox(
                height: 112,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: kPieceThemes.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, i) => _PieceSwatch(
                    theme: kPieceThemes[i],
                    selected: s.pieceTheme == i,
                    onTap: () {
                      click();
                      n.update((x) => x.copyWith(pieceTheme: i));
                    },
                  ),
                ),
              ),
              const SectionTitle('Background'),
              SizedBox(
                height: 74,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: kBackgrounds.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, i) => GestureDetector(
                    onTap: () {
                      click();
                      n.update((x) => x.copyWith(background: i));
                    },
                    child: Container(
                      width: 96,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: kBackgrounds[i].colors),
                        border: Border.all(color: s.background == i ? AppColors.champagne : AppColors.glassBorder, width: s.background == i ? 2.5 : 1),
                      ),
                      alignment: Alignment.bottomCenter,
                      padding: const EdgeInsets.all(6),
                      child: Text(kBackgrounds[i].name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white)),
                    ),
                  ),
                ),
              ),
              const SectionTitle('Appearance'),
              GlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: SwitchListTile(
                  title: const Text('Dark theme'),
                  subtitle: const Text('Turn off for the light ivory theme'),
                  value: s.darkMode,
                  onChanged: (v) => n.update((x) => x.copyWith(darkMode: v)),
                ),
              ),
              const SectionTitle('Camera & animation'),
              GlassCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Camera angle', style: TextStyle(fontWeight: FontWeight.w800)),
                  Wrap(spacing: 8, children: [
                    for (final e in const [(0, 'Low'), (1, 'Standard'), (2, 'High'), (3, 'Top-down')])
                      ChoiceChip(label: Text(e.$2), selected: s.cameraPreset == e.$1, onSelected: (_) => n.update((x) => x.copyWith(cameraPreset: e.$1))),
                  ]),
                  const SizedBox(height: 10),
                  Text('Animation speed  ×${s.animSpeed.toStringAsFixed(1)}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  Slider(min: 0.5, max: 2.0, divisions: 6, value: s.animSpeed, onChanged: (v) => n.update((x) => x.copyWith(animSpeed: v))),
                  Text('Tip: drag the board to rotate, pinch to zoom, long-press to reset the camera.', style: TextStyle(fontSize: 11, color: inkColor(context).withAlpha(150))),
                ]),
              ),
              const SectionTitle('Graphics'),
              GlassCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Wrap(spacing: 8, children: [
                    for (final e in const [(0, 'Auto'), (1, 'High'), (2, 'Medium'), (3, 'Low'), (4, '2D board')])
                      ChoiceChip(label: Text(e.$2), selected: s.quality == e.$1, onSelected: (_) => n.update((x) => x.copyWith(quality: e.$1))),
                  ]),
                  const SizedBox(height: 6),
                  Text('Auto lowers detail (and finally switches to a flat 2D board) if your device cannot hold smooth frame rates. High adds reflections and finer geometry.',
                      style: TextStyle(fontSize: 11, color: inkColor(context).withAlpha(150))),
                ]),
              ),
              const SectionTitle('Sound'),
              GlassCard(
                child: Column(children: [
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Mute all'), value: s.muted, onChanged: (v) => n.update((x) => x.copyWith(muted: v))),
                  _slider('Sound effects', s.sfxVolume, (v) => n.update((x) => x.copyWith(sfxVolume: v)), onEnd: () => ref.read(audioProvider).sfx(Sfx.move, ref.read(settingsProvider))),
                  _slider('Music', s.musicVolume, (v) => n.update((x) => x.copyWith(musicVolume: v))),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Vibration feedback'), value: s.haptics, onChanged: (v) => n.update((x) => x.copyWith(haptics: v))),
                ]),
              ),
              const SectionTitle('Gameplay'),
              GlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Column(children: [
                  SwitchListTile(title: const Text('Highlight legal moves'), value: s.showLegalMoves, onChanged: (v) => n.update((x) => x.copyWith(showLegalMoves: v))),
                  SwitchListTile(title: const Text('Show board coordinates'), value: s.showCoordinates, onChanged: (v) => n.update((x) => x.copyWith(showCoordinates: v))),
                  SwitchListTile(title: const Text('Always promote to queen'), value: s.autoQueen, onChanged: (v) => n.update((x) => x.copyWith(autoQueen: v))),
                  SwitchListTile(title: const Text('Push notifications'), subtitle: const Text('Match invites and your-turn alerts (online)'), value: s.notifications, onChanged: (v) => n.update((x) => x.copyWith(notifications: v))),
                ]),
              ),
              const SectionTitle('Account & engine'),
              GlassCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.public, color: AppColors.royalGold),
                    title: const Text('Online account'),
                    subtitle: Text(online.available ? (online.isSignedIn ? 'Signed in' : 'Not signed in (optional)') : 'Firebase not configured — offline mode'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/online'),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.memory, color: AppColors.royalGold),
                    title: const Text('Chess engine'),
                    subtitle: Text(ai.stockfishReady ? 'Stockfish (native)' : 'Royale Engine (built-in fallback) — Stockfish loads when the AI is first used'),
                  ),
                  const ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.info_outline, color: AppColors.royalGold),
                    title: Text('CHESS ROYALE 3D'),
                    subtitle: Text('Version 1.0.0'),
                  ),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _slider(String label, double v, ValueChanged<double> onChanged, {VoidCallback? onEnd}) => Row(children: [
        SizedBox(width: 108, child: Text(label)),
        Expanded(child: Slider(value: v, onChanged: onChanged, onChangeEnd: onEnd == null ? null : (_) => onEnd())),
        SizedBox(width: 36, child: Text('${(v * 100).round()}%', textAlign: TextAlign.right, style: const TextStyle(fontSize: 12))),
      ]);

  Widget _palette(int current, ValueChanged<int> onPick) {
    return SizedBox(
      height: 40,
      child: ListView(scrollDirection: Axis.horizontal, children: [
        GestureDetector(
          onTap: () => onPick(0),
          child: Container(
            width: 34,
            height: 34,
            margin: const EdgeInsets.only(right: 8, top: 3),
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: current == 0 ? AppColors.champagne : AppColors.glassBorder, width: current == 0 ? 3 : 1)),
            child: const Icon(Icons.auto_awesome, size: 16, color: AppColors.champagne),
          ),
        ),
        for (final c in _swatches)
          GestureDetector(
            onTap: () => onPick(c.value),
            child: Container(
              width: 34,
              height: 34,
              margin: const EdgeInsets.only(right: 8, top: 3),
              decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: current == c.value ? AppColors.champagne : Colors.white24, width: current == c.value ? 3 : 1)),
            ),
          ),
      ]),
    );
  }
}

class _BoardSwatch extends StatelessWidget {
  final BoardTheme theme;
  final bool selected;
  final VoidCallback onTap;
  const _BoardSwatch({required this.theme, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 104,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(colors: [theme.frameA, theme.frameB]),
          border: Border.all(color: selected ? Colors.white : Colors.transparent, width: 2.5),
          boxShadow: selected ? [BoxShadow(color: AppColors.champagne.withAlpha(150), blurRadius: 12)] : null,
        ),
        child: Column(children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: GridView.count(
                crossAxisCount: 4,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (var i = 0; i < 16; i++)
                    Container(color: ((i ~/ 4) + (i % 4)) % 2 == 0 ? theme.lightA : theme.darkA),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(theme.name, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: theme.labelColor)),
        ]),
      ),
    );
  }
}

class _PieceSwatch extends StatelessWidget {
  final PieceTheme theme;
  final bool selected;
  final VoidCallback onTap;
  const _PieceSwatch({required this.theme, required this.selected, required this.onTap});

  Widget _ball(PieceMaterial m) => Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(center: const Alignment(-0.4, -0.5), colors: [Color.lerp(m.base, Colors.white, 0.55)!, m.base, Color.lerp(m.base, Colors.black, 0.45)!]),
          border: Border.all(color: m.detail, width: 2),
          boxShadow: m.rim != null ? [BoxShadow(color: m.rim!.withAlpha(180), blurRadius: 10)] : null,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 104,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: Colors.white.withAlpha(selected ? 34 : 14),
          border: Border.all(color: selected ? AppColors.champagne : AppColors.glassBorder, width: selected ? 2.5 : 1),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [_ball(theme.white), const SizedBox(width: 6), _ball(theme.black)]),
          const SizedBox(height: 10),
          Text(theme.name, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
        ]),
      ),
    );
  }
}
