import 'package:flutter/material.dart';

import '../../chess_engine/types.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/royal_widgets.dart';

const Map<int, String> _glyphWhite = {PAWN: '♙', KNIGHT: '♘', BISHOP: '♗', ROOK: '♖', QUEEN: '♕', KING: '♔'};
const Map<int, String> _glyphBlack = {PAWN: '♟', KNIGHT: '♞', BISHOP: '♝', ROOK: '♜', QUEEN: '♛', KING: '♚'};

class CapturedRow extends StatelessWidget {
  final List<int> pieces; // piece codes captured
  final int advantage; // points ahead (0 = none)
  const CapturedRow({super.key, required this.pieces, this.advantage = 0});

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return SizedBox(
      height: 20,
      child: Row(
        children: [
          Expanded(
            child: ClipRect(
              child: Wrap(
                spacing: 0,
                children: [
                  for (final p in pieces)
                    Text(
                      (pieceColor(p) == WHITE ? _glyphWhite : _glyphBlack)[pieceType(p)]!,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.1,
                        color: pieceColor(p) == WHITE ? (dark ? Colors.white : const Color(0xFF444444)) : (dark ? AppColors.silver : Colors.black),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (advantage > 0)
            Text('+$advantage', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.royalGold)),
        ],
      ),
    );
  }
}

class ClockPill extends StatelessWidget {
  final int ms;
  final bool active;
  const ClockPill({super.key, required this.ms, required this.active});

  @override
  Widget build(BuildContext context) {
    final low = ms < 20000;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(
          colors: active
              ? (low ? const [Color(0xFFE05A5A), Color(0xFF8E1F1F)] : const [Color(0xFFF2D99A), Color(0xFFB8893A)])
              : [Colors.white.withAlpha(24), Colors.white.withAlpha(10)],
        ),
        border: Border.all(color: active ? AppColors.champagne : AppColors.glassBorder),
      ),
      child: Text(
        formatClock(ms),
        style: TextStyle(
          fontFeatures: const [FontFeature.tabularFigures()],
          fontWeight: FontWeight.w900,
          fontSize: 18,
          color: active ? (low ? Colors.white : const Color(0xFF2B1D05)) : inkColor(context),
        ),
      ),
    );
  }
}

class PlayerBar extends StatelessWidget {
  final String name;
  final int rating;
  final int avatar;
  final bool isAi;
  final bool thinking;
  final bool active;
  final List<int> captured;
  final int advantage;
  final int? clockMs;
  final Widget? subtitle;
  const PlayerBar({
    super.key,
    required this.name,
    required this.rating,
    this.avatar = 0,
    this.isAi = false,
    this.thinking = false,
    this.active = false,
    this.captured = const [],
    this.advantage = 0,
    this.clockMs,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      tint: active ? AppColors.royalGold : null,
      child: Row(
        children: [
          AvatarBadge(index: avatar, size: 42, ai: isAi, thinking: thinking),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(children: [
                  Flexible(child: Text(name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14))),
                  const SizedBox(width: 6),
                  Text('($rating)', style: TextStyle(fontSize: 12, color: inkColor(context).withAlpha(170))),
                  if (thinking) ...[
                    const SizedBox(width: 8),
                    const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.champagne)),
                    const SizedBox(width: 4),
                    Text('thinking', style: TextStyle(fontSize: 11, color: AppColors.champagne.withAlpha(220))),
                  ],
                ]),
                CapturedRow(pieces: captured, advantage: advantage),
                if (subtitle != null) subtitle!,
              ],
            ),
          ),
          if (clockMs != null) ClockPill(ms: clockMs!, active: active),
        ],
      ),
    );
  }
}
