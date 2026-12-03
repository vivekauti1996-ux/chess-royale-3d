import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ai/ai_service.dart';
import '../../ai/analysis.dart';
import '../../ai/engine_interface.dart';
import '../../ai/openings.dart';
import '../../chess_engine/board_event.dart';
import '../../chess_engine/game.dart';
import '../../chess_engine/types.dart';
import '../../core/services/audio_service.dart';
import '../../data/models/models.dart';
import '../../data/models/settings.dart';
import '../../data/repositories/repositories.dart';
import '../../online/online_models.dart';
import 'game_config.dart';
import 'providers.dart';

final gameControllerProvider =
    ChangeNotifierProvider.autoDispose.family<GameController, GameConfig>((ref, cfg) {
  final c = GameController(ref, cfg);
  return c;
});

/// Orchestrates one game session: rules, clocks, AI, persistence, online sync.
class GameController extends ChangeNotifier {
  final Ref ref;
  final GameConfig cfg;
  late ChessGame game;

  Uint8List board = Uint8List(128);
  int selected = -1;
  List<int> selectedMoves = [];
  List<int> pendingPromotion = [];
  BoardEvent? event;
  int _seq = 0;
  int lastFrom = -1, lastTo = -1;
  int mateSquare = -1;
  bool flipped = false;

  int whiteMs = 0, blackMs = 0;
  Timer? _clock;
  DateTime? _clockStamp;
  bool aiThinking = false;
  int _aiToken = 0;

  String? aiExplanation;
  AiMoveResult? hint;
  AiMoveResult? analysisResult;
  bool analyzing = false;
  List<String> threats = [];

  String? toast;
  int toastSeq = 0;
  GameSummary? summary;
  DateTime startedAt = DateTime.now();
  bool _finished = false;
  bool _disposed = false;

  // online
  OnlineMatch? online;
  StreamSubscription<OnlineMatch?>? _onlineSub;
  String? rematchMatchId;
  bool drawOfferedToMe = false;
  Timer? _persistDebounce;

  GameController(this.ref, this.cfg) {
    flipped = cfg.mode == GameMode.local ? false : cfg.userColor == BLACK;
    game = ChessGame(fen: cfg.initialFen);
    for (final u in cfg.initialMoves) {
      if (game.playUci(u) == null) break;
    }
    if (cfg.initialMoves.isNotEmpty && game.history.isNotEmpty) {
      final last = game.history.last;
      lastFrom = moveFrom(last.move);
      lastTo = moveTo(last.move);
    }
    board = Uint8List.fromList(game.board);
    whiteMs = cfg.initialWhiteMs > 0 ? cfg.initialWhiteMs : cfg.clockMs;
    blackMs = cfg.initialBlackMs > 0 ? cfg.initialBlackMs : cfg.clockMs;
    if (game.isCheck) _updateCheckState();
    ref.onDispose(_dispose);
    if (cfg.mode == GameMode.online) {
      _startOnline();
    } else {
      _startClock();
      Future<void>.microtask(_maybeAiMove);
    }
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  // ------------------------------------------------------------- getters

  bool get isOver => game.isOver || _finished;
  int get turn => game.turn;
  int get userColor => cfg.mode == GameMode.local ? game.turn : cfg.userColor;
  bool get isUserTurn {
    if (isOver) return false;
    if (cfg.mode == GameMode.local) return true;
    if (cfg.mode == GameMode.online && (online == null || online!.status != 'active')) return false;
    return game.turn == cfg.userColor;
  }

  int get checkSquare => (!isOver && game.isCheck) ? game.pos.king[game.turn] : -1;
  bool get timed => cfg.clockMs > 0 || (online != null && online!.baseMs > 0);
  String get opponentName => cfg.userColor == WHITE ? cfg.blackName : cfg.whiteName;
  bool get canUndo {
    if (!cfg.allowUndo || cfg.mode == GameMode.online || isOver || game.history.isEmpty) return false;
    if (cfg.mode == GameMode.ai && cfg.userColor == BLACK && game.history.length < 2) return false;
    return true;
  }

  List<int> get targets => selectedMoves.map(moveTo).toSet().toList();

  AppSettings get _settings => ref.read(settingsProvider);

  // ------------------------------------------------------------ interaction

  void onSquareTap(int sq) {
    if (isOver || aiThinking || pendingPromotion.isNotEmpty) return;
    if (!isUserTurn) return;
    final pc = game.board[sq];
    if (selected >= 0) {
      final moves = selectedMoves.where((m) => moveTo(m) == sq).toList();
      if (moves.isNotEmpty) {
        if (moves.length > 1) {
          if (_settings.autoQueen) {
            _playHuman(moves.firstWhere((m) => movePromo(m) == QUEEN, orElse: () => moves.first));
          } else {
            pendingPromotion = moves;
            notifyListeners();
          }
          return;
        }
        _playHuman(moves.first);
        return;
      }
    }
    if (pc != 0 && pieceColor(pc) == game.turn && (cfg.mode == GameMode.local || pieceColor(pc) == cfg.userColor)) {
      if (selected == sq) {
        _clearSelection();
      } else {
        selected = sq;
        selectedMoves = game.legalMovesFrom(sq);
        hint = null;
        _sfx(Sfx.click);
      }
      notifyListeners();
    } else if (selected >= 0) {
      _clearSelection();
      notifyListeners();
    }
  }

  void choosePromotion(int type) {
    final m = pendingPromotion.firstWhere((m) => movePromo(m) == type, orElse: () => pendingPromotion.first);
    pendingPromotion = [];
    _playHuman(m);
  }

  void cancelPromotion() {
    pendingPromotion = [];
    notifyListeners();
  }

  void _clearSelection() {
    selected = -1;
    selectedMoves = [];
  }

  void _playHuman(int m) {
    final ok = _commit(m);
    if (ok && cfg.mode == GameMode.online) {
      final id = cfg.onlineMatchId;
      final ply = game.history.length - 1;
      final uci = game.history.last.uci;
      ref.read(onlineServiceProvider).submitMove(id, uci, ply).catchError((Object e) {
        _toast('Move rejected by server: $e');
        // Resync from server state on rejection.
        _resyncFromServer();
      });
    }
  }

  // ---------------------------------------------------------------- moves

  bool _commit(int m, {bool remote = false, String? explanation}) {
    if (isOver) return false;
    final spent = _clockStamp == null ? 0 : DateTime.now().difference(_clockStamp!).inMilliseconds;
    final rec = game.play(m, timeSpentMs: spent);
    if (rec == null) return false;

    final from = moveFrom(m), to = moveTo(m);
    final fl = moveFlags(m);
    var capSq = to;
    if ((fl & FLAG_EP) != 0) capSq = to + (pieceColor(rec.piece) == WHITE ? -16 : 16);
    var rookFrom = -1, rookTo = -1;
    if ((fl & FLAG_KSIDE) != 0) {
      rookFrom = to + 1;
      rookTo = to - 1;
    } else if ((fl & FLAG_QSIDE) != 0) {
      rookFrom = to - 2;
      rookTo = to + 1;
    }
    final isCheck = game.isCheck;
    event = BoardEvent(
      seq: ++_seq,
      from: from,
      to: to,
      piece: rec.piece,
      captured: rec.captured,
      capSq: rec.captured != 0 ? capSq : -1,
      rookFrom: rookFrom,
      rookTo: rookTo,
      promoted: movePromo(m),
      check: isCheck,
    );
    lastFrom = from;
    lastTo = to;
    _clearSelection();
    hint = null;
    analysisResult = null;
    board = Uint8List.fromList(game.board);
    aiExplanation = explanation;
    _applyIncrement(pieceColor(rec.piece));

    // Sounds
    if (game.termination == Termination.checkmate) {
      _sfx(Sfx.checkmate);
    } else if (isCheck) {
      _sfx(Sfx.check);
    } else if (movePromo(m) != 0) {
      _sfx(Sfx.promote);
    } else if ((fl & (FLAG_KSIDE | FLAG_QSIDE)) != 0) {
      _sfx(Sfx.castle);
    } else if (rec.captured != 0) {
      _sfx(Sfx.capture);
    } else {
      _sfx(Sfx.move);
    }
    _updateCheckState();
    _clockStamp = DateTime.now();

    if (cfg.mode == GameMode.local && cfg.autoFlip && !game.isOver) {
      Future<void>.delayed(const Duration(milliseconds: 700), () {
        if (_disposed) return;
        flipped = game.turn == BLACK;
        notifyListeners();
      });
    }
    if (cfg.mode == GameMode.ai) {
      threats = _threatsFor(cfg.userColor);
    }
    _schedulePersist();
    notifyListeners();
    if (game.isOver) {
      _finish();
    } else {
      _maybeAiMove();
    }
    return true;
  }

  void _updateCheckState() {
    mateSquare = (game.termination == Termination.checkmate) ? game.pos.king[game.turn] : -1;
  }

  List<String> _threatsFor(int side) {
    if (game.turn != side) return [];
    return detectThreats(game.pos, side).take(2).map((t) => t.text).toList();
  }

  // ------------------------------------------------------------------- AI

  Future<void> _maybeAiMove() async {
    if (_disposed || cfg.mode != GameMode.ai || isOver) return;
    if (game.turn == cfg.userColor) return;
    final token = ++_aiToken;
    aiThinking = true;
    notifyListeners();
    final started = DateTime.now();
    final ai = ref.read(aiServiceProvider);
    AiMoveResult? res;
    try {
      res = await ai.chooseMove(game, cfg.level);
    } catch (_) {
      res = null;
    }
    // Feel natural: never answer instantly.
    final elapsed = DateTime.now().difference(started).inMilliseconds;
    if (elapsed < 650) await Future<void>.delayed(Duration(milliseconds: 650 - elapsed));
    if (_disposed || token != _aiToken || isOver) return;
    aiThinking = false;
    if (res == null) {
      // Fallback: first legal move (should never happen).
      final legal = game.legalMoves();
      if (legal.isEmpty) {
        notifyListeners();
        return;
      }
      _commit(legal[Random().nextInt(legal.length)]);
      return;
    }
    final mv = game.pos.moveFromUci(res.uci);
    if (mv == null) {
      notifyListeners();
      return;
    }
    final san = game.pos.san(mv);
    final expl = explainMove(game.pos.copy(), mv, [...game.sanList, san]);
    _commit(mv, explanation: 'Played $san. $expl');
  }

  /// Best-move suggestion: draws an arrow but never plays the move.
  Future<void> requestHint() async {
    if (isOver || aiThinking || analyzing || !isUserTurn) return;
    analyzing = true;
    notifyListeners();
    final r = await ref.read(aiServiceProvider).analyze(game, depth: 14, timeMs: 1200);
    analyzing = false;
    if (_disposed) return;
    if (r != null && game.pos.moveFromUci(r.uci) != null) {
      hint = r;
      analysisResult = r;
      final mv = game.pos.moveFromUci(r.uci)!;
      _toast('Hint: ${game.pos.san(mv)} — ${describeEval(r.evalCpWhite, r.mateIn)}');
    }
    notifyListeners();
  }

  Future<void> requestAnalysis() async {
    if (analyzing) return;
    analyzing = true;
    notifyListeners();
    final r = await ref.read(aiServiceProvider).analyze(game, depth: 16, timeMs: 1500);
    analyzing = false;
    if (_disposed) return;
    analysisResult = r;
    notifyListeners();
  }

  List<int> get hintSquares {
    final h = hint;
    if (h == null) return const [];
    final mv = game.pos.moveFromUci(h.uci);
    if (mv == null) return const [];
    return [moveFrom(mv), moveTo(mv)];
  }

  // ---------------------------------------------------------------- undo

  void undo() {
    if (!canUndo) return;
    _aiToken++;
    aiThinking = false;
    var n = 1;
    if (cfg.mode == GameMode.ai) {
      // Take back the AI reply together with the player's move.
      n = game.turn == cfg.userColor ? 2 : 1;
    }
    MoveRecord? last;
    for (var i = 0; i < n; i++) {
      final r = game.undo();
      if (r == null) break;
      last = r;
    }
    if (last == null) return;
    board = Uint8List.fromList(game.board);
    event = BoardEvent(seq: ++_seq, from: moveFrom(last.move), to: moveTo(last.move), piece: last.piece, undo: true);
    if (game.history.isEmpty) {
      lastFrom = -1;
      lastTo = -1;
    } else {
      lastFrom = moveFrom(game.history.last.move);
      lastTo = moveTo(game.history.last.move);
    }
    _clearSelection();
    hint = null;
    aiExplanation = null;
    mateSquare = -1;
    threats = cfg.mode == GameMode.ai ? _threatsFor(cfg.userColor) : [];
    _sfx(Sfx.click);
    _schedulePersist();
    notifyListeners();
    if (cfg.mode == GameMode.ai && game.turn != cfg.userColor) _maybeAiMove();
  }

  void toggleFlip() {
    flipped = !flipped;
    _sfx(Sfx.click);
    notifyListeners();
  }

  // ----------------------------------------------------- resign / draw

  Future<void> resign() async {
    if (isOver) return;
    if (cfg.mode == GameMode.online) {
      try {
        await ref.read(onlineServiceProvider).resign(cfg.onlineMatchId);
      } catch (e) {
        _toast('$e');
      }
      return;
    }
    game.resign(cfg.mode == GameMode.local ? game.turn : cfg.userColor);
    _aiToken++;
    aiThinking = false;
    _finish();
    notifyListeners();
  }

  /// Draw button: claims a draw if one is available, otherwise offers one.
  Future<void> drawAction() async {
    if (isOver) return;
    if (game.canClaimDraw) {
      game.claimDraw();
      _finish();
      notifyListeners();
      return;
    }
    switch (cfg.mode) {
      case GameMode.ai:
        if (game.history.length < 20) {
          _toast('The engine declines: it is too early for a draw.');
          return;
        }
        final r = await ref.read(aiServiceProvider).analyze(game, depth: 10, timeMs: 600);
        if (_disposed) return;
        final aiSide = 1 - cfg.userColor;
        final aiEval = r == null ? 0 : (aiSide == WHITE ? r.evalCpWhite : -r.evalCpWhite);
        if (aiEval <= 30) {
          game.agreeDraw();
          _finish();
          notifyListeners();
        } else {
          _toast('The engine declines the draw offer.');
        }
        break;
      case GameMode.online:
        try {
          await ref.read(onlineServiceProvider).offerDraw(cfg.onlineMatchId);
          _toast('Draw offer sent.');
        } catch (e) {
          _toast('$e');
        }
        break;
      default:
        // Local: the screen asks the other player to confirm, then calls agreeDraw().
        break;
    }
  }

  void agreeDrawLocal() {
    if (isOver) return;
    game.agreeDraw();
    _finish();
    notifyListeners();
  }

  Future<void> respondToDraw(bool accept) async {
    drawOfferedToMe = false;
    notifyListeners();
    try {
      await ref.read(onlineServiceProvider).respondDraw(cfg.onlineMatchId, accept);
    } catch (e) {
      _toast('$e');
    }
  }

  Future<void> requestRematch() async {
    if (cfg.mode == GameMode.online) {
      try {
        await ref.read(onlineServiceProvider).requestRematch(cfg.onlineMatchId);
        _toast('Rematch requested.');
      } catch (e) {
        _toast('$e');
      }
    }
  }

  // ---------------------------------------------------------------- clocks

  void _startClock() {
    if (!timed) return;
    _clockStamp = DateTime.now();
    _clock?.cancel();
    _clock = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
  }

  void _tick() {
    if (_disposed || isOver) return;
    if (cfg.mode == GameMode.online && (online == null || online!.status != 'active')) return;
    final now = DateTime.now();
    final last = _clockStamp ?? now;
    final dt = now.difference(last).inMilliseconds;
    _clockStamp = now;
    if (game.history.isEmpty && cfg.mode != GameMode.local) {
      // clocks start after the first move for online/AI games
      if (cfg.mode == GameMode.online) return;
    }
    if (game.turn == WHITE) {
      whiteMs -= dt;
    } else {
      blackMs -= dt;
    }
    if (whiteMs <= 0 || blackMs <= 0) {
      final loser = whiteMs <= 0 ? WHITE : BLACK;
      if (whiteMs < 0) whiteMs = 0;
      if (blackMs < 0) blackMs = 0;
      if (cfg.mode == GameMode.online) {
        ref.read(onlineServiceProvider).claimTimeout(cfg.onlineMatchId).catchError((Object e) {});
      } else {
        game.timeout(loser);
        _finish();
      }
    }
    notifyListeners();
  }

  void _applyIncrement(int mover) {
    final inc = cfg.mode == GameMode.online ? (online?.incMs ?? 0) : cfg.incrementMs;
    if (inc <= 0) return;
    if (mover == WHITE) {
      whiteMs += inc;
    } else {
      blackMs += inc;
    }
  }

  // ---------------------------------------------------------------- finish

  Future<void> _finish() async {
    if (_finished) return;
    _finished = true;
    _clock?.cancel();
    _persistDebounce?.cancel();
    _aiToken++;
    aiThinking = false;
    _updateCheckState();
    final res = game.result;
    final won = cfg.mode == GameMode.local
        ? res != GameResult.draw
        : (res == GameResult.whiteWins && cfg.userColor == WHITE) || (res == GameResult.blackWins && cfg.userColor == BLACK);
    final draw = res == GameResult.draw;
    if (draw) {
      _sfx(Sfx.click);
    } else if (won) {
      _sfx(Sfx.victory);
    } else {
      _sfx(Sfx.defeat);
    }
    notifyListeners();
    try {
      await _persistResult(won: won, draw: draw);
    } catch (e) {
      debugPrint('Failed to save game: $e');
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> _persistResult({required bool won, required bool draw}) async {
    final db = ref.read(databaseProvider);
    final profile = ref.read(profileProvider);
    final stats0 = await ref.read(gameRepoProvider).stats(profile);
    final opening = OpeningBook.identify(game.sanList)?.name ?? '';
    final id = cfg.id;
    final started = startedAt.millisecondsSinceEpoch;
    final duration = DateTime.now().difference(startedAt).inSeconds;
    final rated = cfg.mode == GameMode.ai;
    var delta = 0;
    var newRating = profile.rating;
    if (rated) {
      final score = draw ? 0.5 : (won ? 1.0 : 0.0);
      delta = ProfileRepository.eloDelta(profile.rating, cfg.level.approxElo, score, stats0.played);
      newRating = max(100, profile.rating + delta);
    }
    if (cfg.mode == GameMode.online && online != null) {
      final myColor = online!.colorOf(ref.read(onlineServiceProvider).uid ?? '');
      delta = myColor == WHITE ? online!.whiteDelta : (myColor == BLACK ? online!.blackDelta : 0);
      newRating = max(100, profile.rating + delta);
    }
    final rec = GameRecord(
      id: id,
      mode: cfg.mode,
      whiteName: cfg.mode == GameMode.online && online != null ? online!.whiteName : cfg.whiteName,
      blackName: cfg.mode == GameMode.online && online != null ? online!.blackName : cfg.blackName,
      userColor: cfg.mode == GameMode.local ? -1 : cfg.userColor,
      result: game.resultString,
      termination: terminationLabel(game.termination),
      startedAt: started,
      durationSec: duration,
      pgn: game.toPgn(white: cfg.whiteName, black: cfg.blackName, opening: opening),
      opening: opening,
      aiLevel: cfg.mode == GameMode.ai ? cfg.level.label : '',
      ratingBefore: profile.rating,
      ratingAfter: newRating,
      plies: game.history.length,
      synced: cfg.mode == GameMode.online,
    );
    final rows = <MoveRow>[
      for (var i = 0; i < game.history.length; i++)
        MoveRow(
            gameId: id,
            ply: i,
            san: game.history[i].san,
            uci: game.history[i].uci,
            fenAfter: game.history[i].fenAfter,
            timeMs: game.history[i].timeSpentMs),
    ];
    await ref.read(gameRepoProvider).save(rec, rows);
    await db.clearActiveGame();

    var updated = profile;
    if (rated || cfg.mode == GameMode.online) {
      final xpGain = draw ? 8 : (won ? 15 + (cfg.mode == GameMode.ai ? cfg.level.index * 5 : 10) : 4);
      updated = profile.copyWith(
          rating: newRating, bestRating: max(profile.bestRating, newRating), xp: profile.xp + xpGain);
      await ref.read(profileProvider.notifier).set(updated);
      await db.addRating(newRating);
    } else {
      updated = profile.copyWith(xp: profile.xp + 3);
      await ref.read(profileProvider.notifier).set(updated);
    }
    final stats = await ref.read(gameRepoProvider).stats(updated);
    final castled = game.history.any((r) => (moveFlags(r.move) & (FLAG_KSIDE | FLAG_QSIDE)) != 0 && pieceColor(r.piece) == (cfg.mode == GameMode.local ? 0 : cfg.userColor));
    final promoted = game.history.any((r) => movePromo(r.move) != 0 && pieceColor(r.piece) == (cfg.mode == GameMode.local ? 0 : cfg.userColor));
    final solved = (await ref.read(puzzleRepoProvider).solved()).values.where((v) => v).length;
    final daily = await ref.read(puzzleRepoProvider).dailySolvedCount();
    final fresh = cfg.mode == GameMode.local
        ? <AchievementDef>[]
        : await ref.read(achievementRepoProvider).evaluate(
            game: GameContext(rec, castled: castled, promoted: promoted),
            stats: stats,
            puzzlesSolved: solved,
            dailySolved: daily);

    final termLabel = terminationLabel(game.termination);
    String text;
    if (cfg.mode == GameMode.local) {
      text = draw ? 'Draw' : (game.result == GameResult.whiteWins ? '${cfg.whiteName} wins' : '${cfg.blackName} wins');
    } else {
      text = draw ? 'Draw' : (won ? 'Victory!' : 'Defeat');
    }
    summary = GameSummary(
      resultText: text,
      detail: termLabel,
      userWon: cfg.mode == GameMode.local ? !draw : won,
      draw: draw,
      ratingDelta: delta,
      newRating: updated.rating,
      achievements: fresh,
    );
    ref.read(dataVersionProvider.notifier).state++;
  }

  // ----------------------------------------------------------- persistence

  void _schedulePersist() {
    if (cfg.mode == GameMode.online || game.isOver) return;
    _persistDebounce?.cancel();
    _persistDebounce = Timer(const Duration(milliseconds: 400), () async {
      if (_disposed || isOver) return;
      final snap = cfg
          .copyWith(
              initialMoves: game.history.map((e) => e.uci).toList(),
              initialWhiteMs: whiteMs,
              initialBlackMs: blackMs)
          .toJson();
      await ref.read(databaseProvider).saveActiveGame(jsonEncode(snap));
      ref.read(dataVersionProvider.notifier).state++;
    });
  }

  // ---------------------------------------------------------------- online

  void _startOnline() {
    final svc = ref.read(onlineServiceProvider);
    _onlineSub = svc.watchMatch(cfg.onlineMatchId).listen(_onMatch, onError: (Object e) => _toast('Connection problem: $e'));
    _clock = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
  }

  void _onMatch(OnlineMatch? m) {
    if (m == null || _disposed) return;
    online = m;
    final svc = ref.read(onlineServiceProvider);
    final myUid = svc.uid ?? '';
    final myColor = m.colorOf(myUid);
    if (myColor >= 0) flipped = myColor == BLACK;
    // Apply remote moves we do not have yet (connection recovery path).
    var applied = false;
    for (var i = game.history.length; i < m.moves.length; i++) {
      final mv = game.pos.moveFromUci(m.moves[i]);
      if (mv == null) break;
      _commit(mv, remote: true);
      applied = true;
    }
    // Server is authoritative on clocks.
    whiteMs = m.whiteMs;
    blackMs = m.blackMs;
    _clockStamp = DateTime.now();
    drawOfferedToMe = m.drawOfferBy.isNotEmpty && m.drawOfferBy != myUid && m.status == 'active';
    if (m.rematchMatchId.isNotEmpty) rematchMatchId = m.rematchMatchId;
    if (m.status == 'finished' && !_finished) {
      _applyServerResult(m);
    }
    if (!applied) notifyListeners();
  }

  void _applyServerResult(OnlineMatch m) {
    if (!game.isOver) {
      switch (m.result) {
        case '1-0':
          game.result = GameResult.whiteWins;
          break;
        case '0-1':
          game.result = GameResult.blackWins;
          break;
        default:
          game.result = GameResult.draw;
      }
      game.termination = _terminationFromServer(m.termination);
    }
    _finish();
  }

  Termination _terminationFromServer(String t) {
    switch (t) {
      case 'checkmate':
        return Termination.checkmate;
      case 'stalemate':
        return Termination.stalemate;
      case 'resignation':
        return Termination.resignation;
      case 'timeout':
        return Termination.timeout;
      case 'agreement':
        return Termination.agreement;
      case 'repetition':
        return Termination.fivefoldRepetition;
      case 'insufficient':
        return Termination.insufficientMaterial;
      case 'abandoned':
        return Termination.abandoned;
      default:
        return Termination.agreement;
    }
  }

  Future<void> _resyncFromServer() async {
    try {
      final m = await ref.read(onlineServiceProvider).getMatch(cfg.onlineMatchId);
      if (m == null) return;
      // Roll back local moves that the server does not know about.
      while (game.history.length > m.moves.length) {
        game.undo();
      }
      board = Uint8List.fromList(game.board);
      event = null;
      notifyListeners();
      _onMatch(m);
    } catch (_) {}
  }

  // ------------------------------------------------------------------ misc

  void _toast(String msg) {
    toast = msg;
    toastSeq++;
    if (!_disposed) notifyListeners();
  }

  void _sfx(Sfx s) {
    ref.read(audioProvider).sfx(s, _settings);
  }

  void _dispose() {
    _disposed = true;
    _clock?.cancel();
    _persistDebounce?.cancel();
    _onlineSub?.cancel();
    _aiToken++;
  }
}
