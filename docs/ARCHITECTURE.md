# Architecture, screens, assets and phase plan

## Module boundaries

| Module | Path | Depends on |
|---|---|---|
| Game Engine | `lib/chess_engine` | nothing (pure Dart) |
| AI | `lib/ai` | Game Engine, `stockfish` plugin |
| Data | `lib/data` | Game Engine (types), sqflite, shared_preferences |
| Online | `lib/online` | Firebase SDKs |
| Presentation | `lib/presentation`, `lib/core` | all of the above through Riverpod providers |

State: `flutter_riverpod` providers for settings, profile, repositories, AI, audio, online; one
`ChangeNotifierProvider.family` (`GameController`) per game session (rules, clocks, AI orchestration, persistence).
Navigation: `go_router` (fade/slide transitions). Android back button handled with `PopScope` (saves the game).

## 3D rendering pipeline (`presentation/widgets/board`)

1. `piece_models.dart` + `mesh.dart` build lathe/box/sphere/"pillow" meshes once per (type, quality) and cache them.
2. Each frame `BoardPainter` projects the board (squares, frame, shadows, highlights, arrows) and each piece with an
   orbit camera (`camera.dart`), culls back faces in screen space, shades vertices (ambient + diffuse + Blinn-Phong +
   rim + sky) and submits one `drawVertices` call per mesh. Pieces and sub-meshes are painter-sorted.
3. `BoardView` owns gestures, animation state (move/capture/castle/promotion/checkmate), particles and adaptive quality.
   It only runs a ticker while something moves.
4. `board2d.dart` is the flat fallback.

## Screen map

`Splash → Home` (logo, avatar, level, rating, settings, animated 3D board, daily challenge card, 8 mode buttons, resume card)

* `/setup/ai`, `/setup/local` – colour, difficulty slider, clock, undo, names
* `/game` – opponent bar (avatar, rating, captured pieces, clock), board, own bar, control panel
  (Undo, Hint, Resign, Draw, Rotate, Moves, Settings), promotion picker, result dialog (rating change, achievements, gold rain)
* `/puzzles`, `/puzzle` (also the daily challenge)
* `/learn`, `/lesson/:id` – interactive academy
* `/history`, `/replay` – list, import PGN/FEN, stepping, engine analysis, export
* `/profile` – stats, chart, openings, achievements
* `/settings` – boards, pieces, backgrounds, camera, graphics, sound, gameplay, account
* `/online` – account, quick match, private rooms, friends

## Assets

| Asset | Source |
|---|---|
| 3D pieces / board | generated in code (no files) |
| Sound effects, music | `tool/gen_assets.py` → `assets/sounds/*.wav` (22 kHz mono, 1.5 MB total) |
| Launcher icons | `tool/gen_assets.py` → `android/app/src/main/res/mipmap-*` |
| Fonts | system fonts (serif for display text) |

## Phases

| Phase | Scope | Status |
|---|---|---|
| 1 | Architecture, navigation, premium UI, 3D board | implemented |
| 2 | Rules, validation, offline play | implemented, perft-verified logic |
| 3 | Stockfish + levels | implemented (plugin adapter + fallback) |
| 4 | History, stats, customisation | implemented |
| 5 | Online + Firebase | implemented (client + Functions + rules); needs your Firebase project |
| 6 | Tests, optimisation, release builds | tests + CI included; builds run in GitHub Actions |
