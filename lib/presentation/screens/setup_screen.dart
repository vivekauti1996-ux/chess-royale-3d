import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../ai/ai_service.dart';
import '../../chess_engine/types.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/royal_widgets.dart';
import '../../data/models/models.dart';
import '../controllers/game_config.dart';
import '../controllers/providers.dart';
import 'home_screen.dart';

class TimeControl {
  final String label;
  final int minutes;
  final int incSeconds;
  const TimeControl(this.label, this.minutes, this.incSeconds);
}

const List<TimeControl> kTimeControls = [
  TimeControl('No clock', 0, 0),
  TimeControl('3 min', 3, 0),
  TimeControl('5 min', 5, 0),
  TimeControl('10 min', 10, 0),
  TimeControl('15 | 10', 15, 10),
  TimeControl('30 min', 30, 0),
];

const Map<AiLevel, String> _levelBlurb = {
  AiLevel.beginner: 'Makes frequent mistakes. Perfect for learning.',
  AiLevel.easy: 'Plays quickly and misses tactics.',
  AiLevel.medium: 'A solid club-level opponent.',
  AiLevel.hard: 'Punishes mistakes. Calculates deeply.',
  AiLevel.expert: 'Strong tactical and positional play.',
  AiLevel.master: 'Near-maximum strength.',
  AiLevel.grandmaster: 'Full Stockfish strength. Good luck!',
};

class SetupScreen extends ConsumerStatefulWidget {
  final String mode;
  const SetupScreen({super.key, required this.mode});

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  int color = 0; // 0 white, 1 black, 2 random
  AiLevel level = AiLevel.medium;
  int tc = 0;
  bool undo = true;
  bool autoFlip = true;
  late final TextEditingController p1 = TextEditingController(text: ref.read(profileProvider).name);
  final TextEditingController p2 = TextEditingController(text: 'Player 2');

  bool get isAi => widget.mode == 'ai';

  @override
  void dispose() {
    p1.dispose();
    p2.dispose();
    super.dispose();
  }

  void _start() {
    final profile = ref.read(profileProvider);
    final t = kTimeControls[tc];
    final clock = t.minutes * 60 * 1000;
    final inc = t.incSeconds * 1000;
    if (isAi) {
      final c = color == 2 ? Random().nextInt(2) : color;
      final me = profile.name;
      context.pushReplacement(
          '/game',
          extra: GameConfig(
            id: newSessionId(),
            mode: GameMode.ai,
            userColor: c,
            level: level,
            whiteName: c == 0 ? me : '${level.label} AI',
            blackName: c == 0 ? '${level.label} AI' : me,
            whiteRating: c == 0 ? profile.rating : level.approxElo,
            blackRating: c == 0 ? level.approxElo : profile.rating,
            clockMs: clock,
            incrementMs: inc,
            allowUndo: undo,
          ));
    } else {
      context.pushReplacement(
          '/game',
          extra: GameConfig(
            id: newSessionId(),
            mode: GameMode.local,
            whiteName: p1.text.trim().isEmpty ? 'Player 1' : p1.text.trim(),
            blackName: p2.text.trim().isEmpty ? 'Player 2' : p2.text.trim(),
            clockMs: clock,
            incrementMs: inc,
            allowUndo: undo,
            autoFlip: autoFlip,
          ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: Text(isAi ? 'PLAY AGAINST AI' : 'TWO PLAYER OFFLINE')),
      body: RoyalBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 64, 16, 24),
            children: [
              if (isAi) ...[
                const SectionTitle('Play as'),
                Row(children: [
                  for (final e in [(0, 'White', Icons.circle_outlined), (1, 'Black', Icons.circle), (2, 'Random', Icons.shuffle)])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: _choice(e.$2, e.$3, color == e.$1, () => setState(() => color = e.$1)),
                      ),
                    ),
                ]),
                const SectionTitle('Difficulty'),
                GlassCard(
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          GoldText(level.label.toUpperCase(), size: 20, letterSpacing: 2),
                          Text('≈ ${level.approxElo} Elo', style: TextStyle(color: inkColor(context).withAlpha(200), fontWeight: FontWeight.w700)),
                        ],
                      ),
                      Slider(
                        min: 0,
                        max: (AiLevel.values.length - 1).toDouble(),
                        divisions: AiLevel.values.length - 1,
                        value: level.index.toDouble(),
                        onChanged: (v) => setState(() => level = AiLevel.values[v.round()]),
                      ),
                      Text(_levelBlurb[level]!, textAlign: TextAlign.center, style: TextStyle(color: inkColor(context).withAlpha(190))),
                      const SizedBox(height: 4),
                      Text('You can change the difficulty for the next game at any time.',
                          textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: inkColor(context).withAlpha(130))),
                    ],
                  ),
                ),
              ] else ...[
                const SectionTitle('Players'),
                GlassCard(
                  child: Column(children: [
                    _field(p1, 'White player', Icons.circle_outlined),
                    const SizedBox(height: 10),
                    _field(p2, 'Black player', Icons.circle),
                  ]),
                ),
              ],
              const SectionTitle('Chess clock'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < kTimeControls.length; i++)
                    ChoiceChip(
                      label: Text(kTimeControls[i].label),
                      selected: tc == i,
                      onSelected: (_) => setState(() => tc = i),
                      selectedColor: AppColors.royalGold,
                      labelStyle: TextStyle(color: tc == i ? const Color(0xFF2B1D05) : inkColor(context), fontWeight: FontWeight.w700),
                    ),
                ],
              ),
              const SectionTitle('Options'),
              GlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Column(children: [
                  SwitchListTile(
                    value: undo,
                    onChanged: (v) => setState(() => undo = v),
                    title: const Text('Allow undo'),
                    subtitle: const Text('Casual games only'),
                  ),
                  if (!isAi)
                    SwitchListTile(
                      value: autoFlip,
                      onChanged: (v) => setState(() => autoFlip = v),
                      title: const Text('Flip board after each move'),
                      subtitle: const Text('Face the player whose turn it is'),
                    ),
                ]),
              ),
              const SizedBox(height: 22),
              GlossyButton(label: 'START GAME', icon: Icons.play_arrow_rounded, style: GlossStyle.gold, onPressed: _start),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController c, String label, IconData icon) => TextField(
        controller: c,
        maxLength: 18,
        decoration: InputDecoration(
          counterText: '',
          labelText: label,
          prefixIcon: Icon(icon, color: AppColors.royalGold),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
      );

  Widget _choice(String label, IconData icon, bool sel, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: sel ? AppColors.goldGradient : null,
            color: sel ? null : Colors.white.withAlpha(14),
            border: Border.all(color: sel ? AppColors.champagne : AppColors.glassBorder),
          ),
          child: Column(children: [
            Icon(icon, color: sel ? const Color(0xFF2B1D05) : AppColors.champagne),
            const SizedBox(height: 6),
            Text(label, style: TextStyle(fontWeight: FontWeight.w800, color: sel ? const Color(0xFF2B1D05) : inkColor(context))),
          ]),
        ),
      );
}
