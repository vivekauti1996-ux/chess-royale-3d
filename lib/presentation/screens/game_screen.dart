import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../ai/analysis.dart';
import '../../ai/openings.dart';
import '../../chess_engine/types.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/royal_widgets.dart';
import '../../data/models/models.dart';
import '../controllers/game_config.dart';
import '../controllers/game_controller.dart';
import '../controllers/providers.dart';
import '../widgets/board/board_view.dart';
import '../widgets/board/board_themes.dart';
import '../widgets/player_bar.dart';
import 'home_screen.dart';

class GameScreen extends ConsumerStatefulWidget {
  final GameConfig config;
  const GameScreen({super.key, required this.config});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  bool _resultShown = false;
  bool _drawDialog = false;
  bool _navigatedRematch = false;

  GameConfig get cfg => widget.config;

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(gameControllerProvider(cfg));
    final settings = ref.watch(settingsProvider);
    final profile = ref.watch(profileProvider);

    ref.listen<int>(gameControllerProvider(cfg).select((c) => c.toastSeq), (_, __) {
      final t = ref.read(gameControllerProvider(cfg)).toast;
      if (t != null && mounted) showToast(context, t);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ctrl.summary != null && !_resultShown) {
        _resultShown = true;
        _showResult(ctrl);
      }
      if (ctrl.drawOfferedToMe && !_drawDialog && !ctrl.isOver) {
        _drawDialog = true;
        _showDrawOffer(ctrl);
      }
      if (ctrl.rematchMatchId != null && !_navigatedRematch && cfg.mode == GameMode.online) {
        _navigatedRematch = true;
        context.pushReplacement('/online', extra: ctrl.rematchMatchId);
      }
    });

    // Layout: the player shown at the bottom is the side facing the camera.
    final bottomColor = ctrl.flipped ? BLACK : WHITE;
    final topColor = 1 - bottomColor;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _confirmLeave(ctrl);
      },
      child: Scaffold(
        body: RoyalBackground(
          child: SafeArea(
            child: Stack(
              children: [
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                      child: _bar(ctrl, topColor, profile),
                    ),
                    _infoStrip(ctrl),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: BoardView(
                          board: ctrl.board,
                          settings: settings,
                          flipped: ctrl.flipped,
                          selected: ctrl.selected,
                          targets: settings.showLegalMoves ? ctrl.targets : const [],
                          lastFrom: ctrl.lastFrom,
                          lastTo: ctrl.lastTo,
                          checkSquare: ctrl.checkSquare,
                          mateSquare: ctrl.mateSquare,
                          event: ctrl.event,
                          arrows: [
                            if (ctrl.hintSquares.length == 2) ctrl.hintSquares,
                          ],
                          onSquareTap: ctrl.onSquareTap,
                          onPerformanceLow: () => showToast(context, 'Switched to 2D mode for smoother play. Change it in Settings > Graphics.'),
                        ),
                      ),
                    ),
                    _openingLabel(ctrl),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
                      child: _bar(ctrl, bottomColor, profile),
                    ),
                    _controls(ctrl),
                  ],
                ),
                if (ctrl.pendingPromotion.isNotEmpty) _promotionOverlay(ctrl),
                if (ctrl.summary?.userWon == true && _resultShown) const Positioned.fill(child: GoldRain()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- bars

  Widget _bar(GameController c, int color, UserProfile profile) {
    final isWhite = color == WHITE;
    final online = c.online;
    var name = isWhite ? cfg.whiteName : cfg.blackName;
    var rating = isWhite ? cfg.whiteRating : cfg.blackRating;
    if (online != null) {
      name = isWhite ? online.whiteName : online.blackName;
      rating = isWhite ? online.whiteRating : online.blackRating;
    }
    final isAiSide = cfg.mode == GameMode.ai && color != cfg.userColor;
    final mine = cfg.mode != GameMode.local && color == cfg.userColor;
    final capBy = c.game.capturedBy(color);
    final mat = c.game.materialBalance;
    final adv = ((isWhite ? mat : -mat) / 100).round();
    final active = !c.isOver && c.turn == color;
    return PlayerBar(
      name: name,
      rating: rating,
      avatar: mine ? profile.avatar : (isAiSide ? 0 : (color == WHITE ? 1 : 4)),
      isAi: isAiSide,
      thinking: isAiSide && c.aiThinking,
      active: active,
      captured: capBy,
      advantage: adv > 0 ? adv : 0,
      clockMs: c.timed ? (isWhite ? c.whiteMs : c.blackMs) : null,
    );
  }

  Widget _infoStrip(GameController c) {
    String? text;
    IconData icon = Icons.lightbulb;
    Color color = AppColors.champagne;
    if (c.isOver) {
      text = null;
    } else if (cfg.mode == GameMode.online && (c.online == null || c.online!.status != 'active')) {
      text = c.online == null ? 'Connecting…' : 'Waiting for opponent…';
      icon = Icons.wifi_tethering;
    } else if (c.threats.isNotEmpty && c.isUserTurn) {
      text = c.threats.first;
      icon = Icons.warning_amber_rounded;
      color = const Color(0xFFFFB35A);
    } else if (cfg.mode == GameMode.ai && c.aiExplanation != null) {
      text = c.aiExplanation;
    } else if (c.game.isCheck) {
      text = '${c.turn == WHITE ? 'White' : 'Black'} is in check';
      icon = Icons.priority_high;
      color = const Color(0xFFFF7A7A);
    }
    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      child: text == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
              child: Row(children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 6),
                Expanded(child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: inkColor(context).withAlpha(220)))),
              ]),
            ),
    );
  }

  Widget _openingLabel(GameController c) {
    final o = OpeningBook.identify(c.game.sanList);
    if (o == null) return const SizedBox(height: 4);
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 4),
      child: Text('${o.eco} · ${o.name}', style: TextStyle(fontSize: 11, letterSpacing: 0.6, color: AppColors.royalGold.withAlpha(220))),
    );
  }

  // ------------------------------------------------------------ controls

  Widget _controls(GameController c) {
    final items = <_Ctl>[
      _Ctl('Undo', Icons.undo, c.canUndo ? c.undo : null),
      _Ctl('Hint', Icons.lightbulb_outline, (c.isUserTurn && !c.aiThinking && cfg.mode != GameMode.online) ? c.requestHint : null, busy: c.analyzing),
      _Ctl('Resign', Icons.flag_outlined, c.isOver ? null : () => _confirmResign(c)),
      _Ctl('Draw', Icons.handshake_outlined, c.isOver ? null : () => _drawPressed(c), badge: c.game.canClaimDraw),
      _Ctl('Rotate', Icons.screen_rotation_alt_outlined, c.toggleFlip),
      _Ctl('Moves', Icons.format_list_numbered, () => _showMoves(c)),
      _Ctl('Settings', Icons.tune, () => _showQuickSettings(c)),
    ];
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(colors: [Colors.white.withAlpha(22), Colors.white.withAlpha(8)]),
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [for (final i in items) _ctlButton(i)],
      ),
    );
  }

  Widget _ctlButton(_Ctl i) {
    final enabled = i.onTap != null;
    return InkResponse(
      onTap: i.onTap,
      radius: 30,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Stack(clipBehavior: Clip.none, children: [
            i.busy
                ? const SizedBox(width: 24, height: 24, child: Padding(padding: EdgeInsets.all(3), child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.champagne)))
                : Icon(i.icon, size: 24, color: enabled ? AppColors.champagne : inkColor(context).withAlpha(70)),
            if (i.badge)
              Positioned(right: -2, top: -2, child: Container(width: 9, height: 9, decoration: const BoxDecoration(color: Color(0xFF4CD6A0), shape: BoxShape.circle))),
          ]),
          const SizedBox(height: 2),
          Text(i.label, style: TextStyle(fontSize: 10, color: enabled ? inkColor(context).withAlpha(220) : inkColor(context).withAlpha(70))),
        ]),
      ),
    );
  }

  // ------------------------------------------------------------- actions

  Future<void> _confirmResign(GameController c) async {
    final ok = await _confirm('Resign this game?', cfg.mode == GameMode.local ? '${c.turn == WHITE ? cfg.whiteName : cfg.blackName} resigns and the opponent wins.' : 'The game will be counted as a loss.', 'Resign');
    if (ok == true) c.resign();
  }

  Future<void> _drawPressed(GameController c) async {
    if (cfg.mode == GameMode.local && !c.game.canClaimDraw) {
      final ok = await _confirm('Draw offer', 'Does the other player accept a draw?', 'Accept draw');
      if (ok == true) c.agreeDrawLocal();
      return;
    }
    await c.drawAction();
  }

  Future<bool?> _confirm(String title, String body, String action) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
        ],
      ),
    );
  }

  Future<void> _confirmLeave(GameController c) async {
    if (c.isOver || c.game.history.isEmpty) {
      if (mounted) context.go('/home');
      return;
    }
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave the game?'),
        content: Text(cfg.mode == GameMode.online
            ? 'Leaving does not end the match. You can rejoin from the Online screen, but your clock keeps running.'
            : 'Your game is saved automatically — you can resume it from the home screen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'stay'), child: const Text('Keep playing')),
          if (cfg.mode != GameMode.online) TextButton(onPressed: () => Navigator.pop(ctx, 'resign'), child: const Text('Resign')),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'leave'), child: const Text('Leave')),
        ],
      ),
    );
    if (!mounted) return;
    if (res == 'leave') {
      context.go('/home');
    } else if (res == 'resign') {
      await c.resign();
    }
  }

  void _showDrawOffer(GameController c) async {
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Draw offered'),
        content: const Text('Your opponent offers a draw. Do you accept?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Decline')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Accept')),
        ],
      ),
    );
    _drawDialog = false;
    c.respondToDraw(ok == true);
  }

  void _showMoves(GameController c) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark(context) ? AppColors.midnight : const Color(0xFFFBF7EE),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        minChildSize: 0.35,
        maxChildSize: 0.92,
        builder: (_, sc) => MoveListSheet(controller: sc, game: c.game, white: cfg.whiteName, black: cfg.blackName),
      ),
    );
  }

  void _showQuickSettings(GameController c) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark(context) ? AppColors.midnight : const Color(0xFFFBF7EE),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => _QuickSettings(ctrl: c),
    );
  }

  Widget _promotionOverlay(GameController c) {
    final color = c.turn;
    const glyphW = {QUEEN: '♕', ROOK: '♖', BISHOP: '♗', KNIGHT: '♘'};
    const glyphB = {QUEEN: '♛', ROOK: '♜', BISHOP: '♝', KNIGHT: '♞'};
    return Positioned.fill(
      child: GestureDetector(
        onTap: c.cancelPromotion,
        child: Container(
          color: Colors.black.withAlpha(150),
          alignment: Alignment.center,
          child: GlassCard(
            blur: true,
            padding: const EdgeInsets.all(18),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const GoldText('PROMOTE PAWN', size: 18),
              const SizedBox(height: 14),
              Row(mainAxisSize: MainAxisSize.min, children: [
                for (final t in const [QUEEN, ROOK, BISHOP, KNIGHT])
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: GestureDetector(
                      onTap: () => c.choosePromotion(t),
                      child: Container(
                        width: 62,
                        height: 62,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: AppColors.goldGradient,
                          boxShadow: [BoxShadow(color: AppColors.royalGold.withAlpha(120), blurRadius: 14)],
                        ),
                        alignment: Alignment.center,
                        child: Text((color == WHITE ? glyphW : glyphB)[t]!, style: const TextStyle(fontSize: 36, color: Color(0xFF2B1D05))),
                      ),
                    ),
                  ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  void _showResult(GameController c) {
    final s = c.summary!;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Stack(
        children: [
          if (s.userWon) const Positioned.fill(child: GoldRain()),
          Dialog(
            backgroundColor: isDark(ctx) ? AppColors.midnight : const Color(0xFFFBF7EE),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28), side: const BorderSide(color: AppColors.royalGold)),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(s.draw ? Icons.handshake : (s.userWon ? Icons.emoji_events : Icons.sentiment_dissatisfied),
                    size: 54, color: s.userWon ? AppColors.royalGold : AppColors.silver),
                const SizedBox(height: 8),
                GoldText(s.resultText.toUpperCase(), size: 26, letterSpacing: 3),
                Text(s.detail, style: TextStyle(color: inkColor(ctx).withAlpha(190))),
                if (cfg.mode == GameMode.ai || cfg.mode == GameMode.online) ...[
                  const SizedBox(height: 14),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.trending_up, color: AppColors.royalGold),
                    const SizedBox(width: 6),
                    Text('${s.newRating}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                    const SizedBox(width: 8),
                    Text(s.ratingDelta >= 0 ? '+${s.ratingDelta}' : '${s.ratingDelta}',
                        style: TextStyle(fontWeight: FontWeight.w800, color: s.ratingDelta >= 0 ? const Color(0xFF4CD6A0) : const Color(0xFFFF7A7A))),
                  ]),
                ],
                for (final a in s.achievements) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: AppColors.royalGold.withAlpha(36), border: Border.all(color: AppColors.royalGold)),
                    child: Row(children: [
                      const Icon(Icons.military_tech, color: AppColors.royalGold),
                      const SizedBox(width: 8),
                      Expanded(child: Text('Achievement unlocked: ${a.title}', style: const TextStyle(fontWeight: FontWeight.w700))),
                    ]),
                  ),
                ],
                const SizedBox(height: 18),
                if (cfg.mode == GameMode.online)
                  GlossyButton(
                    label: 'REMATCH',
                    icon: Icons.replay,
                    style: GlossStyle.gold,
                    compact: true,
                    onPressed: () {
                      c.requestRematch();
                    },
                  )
                else
                  GlossyButton(
                    label: 'PLAY AGAIN',
                    icon: Icons.replay,
                    style: GlossStyle.gold,
                    compact: true,
                    onPressed: () {
                      Navigator.pop(ctx);
                      final next = GameConfig(
                        id: newSessionId(),
                        mode: cfg.mode,
                        userColor: cfg.mode == GameMode.ai ? 1 - cfg.userColor : 0,
                        level: cfg.level,
                        whiteName: cfg.mode == GameMode.ai ? cfg.blackName : cfg.whiteName,
                        blackName: cfg.mode == GameMode.ai ? cfg.whiteName : cfg.blackName,
                        whiteRating: cfg.mode == GameMode.ai ? cfg.blackRating : cfg.whiteRating,
                        blackRating: cfg.mode == GameMode.ai ? cfg.whiteRating : cfg.blackRating,
                        clockMs: cfg.clockMs,
                        incrementMs: cfg.incrementMs,
                        allowUndo: cfg.allowUndo,
                        autoFlip: cfg.autoFlip,
                      );
                      context.pushReplacement('/game', extra: next);
                    },
                  ),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: GlossyButton(
                      label: 'REVIEW',
                      icon: Icons.fact_check,
                      compact: true,
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openReview(c);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GlossyButton(
                      label: 'HOME',
                      icon: Icons.home,
                      compact: true,
                      onPressed: () {
                        Navigator.pop(ctx);
                        context.go('/home');
                      },
                    ),
                  ),
                ]),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  void _openReview(GameController c) {
    final pgn = c.game.toPgn(white: cfg.whiteName, black: cfg.blackName);
    final rec = GameRecord(
      id: cfg.id,
      mode: cfg.mode,
      whiteName: cfg.whiteName,
      blackName: cfg.blackName,
      userColor: cfg.mode == GameMode.local ? -1 : cfg.userColor,
      result: c.game.resultString,
      termination: terminationLabel(c.game.termination),
      startedAt: DateTime.now().millisecondsSinceEpoch,
      durationSec: 0,
      pgn: pgn,
      plies: c.game.history.length,
    );
    context.pushReplacement('/replay', extra: rec);
  }
}

class _Ctl {
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool busy;
  final bool badge;
  _Ctl(this.label, this.icon, this.onTap, {this.busy = false, this.badge = false});
}

/// Two-column move list with PGN copy.
class MoveListSheet extends StatelessWidget {
  final ScrollController controller;
  final dynamic game; // ChessGame
  final String white;
  final String black;
  const MoveListSheet({super.key, required this.controller, required this.game, required this.white, required this.black});

  @override
  Widget build(BuildContext context) {
    final sans = (game.sanList as List<String>);
    final rows = <Widget>[];
    for (var i = 0; i < sans.length; i += 2) {
      rows.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          SizedBox(width: 34, child: Text('${i ~/ 2 + 1}.', style: TextStyle(color: AppColors.royalGold.withAlpha(220), fontWeight: FontWeight.w700))),
          Expanded(child: Text(sans[i], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
          Expanded(child: Text(i + 1 < sans.length ? sans[i + 1] : '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
        ]),
      ));
    }
    return Column(
      children: [
        const SizedBox(height: 10),
        Container(width: 44, height: 4, decoration: BoxDecoration(color: AppColors.royalGold.withAlpha(120), borderRadius: BorderRadius.circular(2))),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 12, 4),
          child: Row(children: [
            const GoldText('MOVE HISTORY', size: 16),
            const Spacer(),
            IconButton(
              tooltip: 'Copy PGN',
              icon: const Icon(Icons.copy, color: AppColors.champagne),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: game.toPgn(white: white, black: black) as String));
                showToast(context, 'PGN copied to clipboard');
              },
            ),
            IconButton(
              tooltip: 'Copy FEN',
              icon: const Icon(Icons.grid_on, color: AppColors.champagne),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: game.fen as String));
                showToast(context, 'FEN copied to clipboard');
              },
            ),
          ]),
        ),
        Expanded(
          child: sans.isEmpty
              ? const Center(child: Text('No moves yet'))
              : ListView(controller: controller, padding: const EdgeInsets.symmetric(horizontal: 20), children: rows),
        ),
      ],
    );
  }
}

class _QuickSettings extends ConsumerWidget {
  final GameController ctrl;
  const _QuickSettings({required this.ctrl});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final a = ctrl.analysisResult;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: AppColors.royalGold.withAlpha(120), borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 12),
            const GoldText('GAME SETTINGS', size: 16),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Sound'),
              value: !s.muted,
              onChanged: (v) => n.update((x) => x.copyWith(muted: !v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Highlight legal moves'),
              value: s.showLegalMoves,
              onChanged: (v) => n.update((x) => x.copyWith(showLegalMoves: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Auto-queen promotion'),
              value: s.autoQueen,
              onChanged: (v) => n.update((x) => x.copyWith(autoQueen: v)),
            ),
            const Text('Camera angle'),
            Wrap(spacing: 8, children: [
              for (final e in const [(0, 'Low'), (1, 'Standard'), (2, 'High'), (3, 'Top-down')])
                ChoiceChip(
                  label: Text(e.$2),
                  selected: s.cameraPreset == e.$1,
                  onSelected: (_) => n.update((x) => x.copyWith(cameraPreset: e.$1)),
                ),
            ]),
            const SizedBox(height: 8),
            const Text('Graphics'),
            Wrap(spacing: 8, children: [
              for (final e in const [(0, 'Auto'), (1, 'High'), (2, 'Medium'), (3, 'Low'), (4, '2D')])
                ChoiceChip(
                  label: Text(e.$2),
                  selected: s.quality == e.$1,
                  onSelected: (_) => n.update((x) => x.copyWith(quality: e.$1)),
                ),
            ]),
            const SizedBox(height: 8),
            Text('Board: ${kBoardThemes[s.boardTheme].name}  ·  Tap Settings on the home screen for all themes.', style: TextStyle(fontSize: 12, color: inkColor(context).withAlpha(150))),
            const Divider(height: 28),
            GlossyButton(
              label: 'ANALYZE POSITION',
              icon: Icons.insights,
              compact: true,
              onPressed: () async {
                await ctrl.requestAnalysis();
                if (context.mounted) {
                  Navigator.pop(context);
                  _showAnalysis(context, ctrl);
                }
              },
            ),
            if (a != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Last analysis: ${describeEval(a.evalCpWhite, a.mateIn)}')),
          ]),
        ),
      ),
    );
  }

  void _showAnalysis(BuildContext context, GameController c) {
    final r = c.analysisResult;
    if (r == null) return;
    final mv = c.game.pos.moveFromUci(r.uci);
    final san = mv == null ? r.uci : c.game.pos.san(mv);
    final whiteShare = ((r.evalCpWhite.clamp(-600, 600).toInt() + 600) / 1200).clamp(0.05, 0.95).toDouble();
    final threats = [
      ...detectThreats(c.game.pos, WHITE).map((t) => t.text),
      ...detectThreats(c.game.pos, BLACK).map((t) => t.text),
    ];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDark(context) ? AppColors.midnight : const Color(0xFFFBF7EE),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const GoldText('POSITION ANALYSIS', size: 16),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 16,
                child: Row(children: [
                  Expanded(flex: (whiteShare * 1000).round(), child: Container(color: Colors.white)),
                  Expanded(flex: ((1 - whiteShare) * 1000).round(), child: Container(color: const Color(0xFF16171D))),
                ]),
              ),
            ),
            const SizedBox(height: 8),
            Text(describeEval(r.evalCpWhite, r.mateIn), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            Text('Best move: $san  ·  ${r.engine} depth ${r.depth}'),
            if (threats.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text('Threats', style: TextStyle(fontWeight: FontWeight.w800)),
              for (final t in threats.take(4)) Text('• $t', style: const TextStyle(fontSize: 13)),
            ],
          ]),
        ),
      ),
    );
  }
}
