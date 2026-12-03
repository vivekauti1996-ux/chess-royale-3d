import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/royal_widgets.dart';
import '../../data/models/models.dart';
import '../../online/online_models.dart';
import '../../online/online_service.dart';
import '../controllers/game_config.dart';
import '../controllers/providers.dart';

class OnlineScreen extends ConsumerStatefulWidget {
  final String? openMatchId;
  const OnlineScreen({super.key, this.openMatchId});

  @override
  ConsumerState<OnlineScreen> createState() => _OnlineScreenState();
}

class _OnlineScreenState extends ConsumerState<OnlineScreen> {
  final email = TextEditingController();
  final pass = TextEditingController();
  final code = TextEditingController();
  final friendCode = TextEditingController();
  int tc = 0; // 0 none, 1 = 5 min, 2 = 10 min, 3 = 3|2
  bool busy = false;
  OnlineProfile? myProfile;
  List<Friend> friends = [];
  String? myCode;
  StreamSubscription<dynamic>? _authSub;
  bool _cancelSearch = false;

  static const _tcs = [
    ('Untimed', 0, 0),
    ('5 min', 5 * 60000, 0),
    ('10 min', 10 * 60000, 0),
    ('3 | 2', 3 * 60000, 2000),
  ];

  @override
  void initState() {
    super.initState();
    final svc = ref.read(onlineServiceProvider);
    _authSub = svc.authChanges().listen((_) {
      if (mounted) setState(() {});
      _loadProfile();
    });
    _loadFriends();
    _loadProfile();
    if (widget.openMatchId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openMatch(widget.openMatchId!));
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    email.dispose();
    pass.dispose();
    code.dispose();
    friendCode.dispose();
    super.dispose();
  }

  Future<void> _loadFriends() async {
    final f = await ref.read(friendRepoProvider).all();
    if (mounted) setState(() => friends = f);
  }

  Future<void> _loadProfile() async {
    final svc = ref.read(onlineServiceProvider);
    if (!svc.available || !svc.isSignedIn) return;
    try {
      final p = await svc.ensureProfile(ref.read(profileProvider).name);
      if (mounted) setState(() {
            myProfile = p;
            myCode = p.friendCode;
          });
      // keep the local rating display in sync with the server rating
      final local = ref.read(profileProvider);
      if (p.rating != local.rating && p.games > 0) {
        await ref.read(profileProvider.notifier).set(local.copyWith(rating: p.rating));
      }
    } catch (_) {}
  }

  Future<T?> _guard<T>(Future<T> Function() f) async {
    setState(() => busy = true);
    try {
      return await f();
    } on OnlineException catch (e) {
      if (mounted) showToast(context, e.message);
    } catch (e) {
      if (mounted) showToast(context, '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
    return null;
  }

  Future<void> _openMatch(String id) async {
    final svc = ref.read(onlineServiceProvider);
    final m = await _guard(() => svc.getMatch(id));
    if (m == null || !mounted) return;
    final uid = svc.uid ?? '';
    var color = m.colorOf(uid);
    if (color < 0) color = 0;
    context.pushReplacement(
        '/game',
        extra: GameConfig(
          id: 'online_${m.id}',
          mode: GameMode.online,
          userColor: color,
          whiteName: m.whiteName,
          blackName: m.blackName,
          whiteRating: m.whiteRating,
          blackRating: m.blackRating,
          clockMs: m.baseMs,
          incrementMs: m.incMs,
          allowUndo: false,
          onlineMatchId: m.id,
          initialMoves: m.moves,
        ));
  }

  Future<void> _quickMatch() async {
    final svc = ref.read(onlineServiceProvider);
    final p = ref.read(profileProvider);
    _cancelSearch = false;
    final t = _tcs[tc];
    final future = svc.findMatch(name: p.name, rating: p.rating, baseMs: t.$2, incMs: t.$3);
    if (!mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Finding an opponent…'),
        content: const Row(children: [SizedBox(width: 28, height: 28, child: CircularProgressIndicator(color: AppColors.royalGold)), SizedBox(width: 16), Expanded(child: Text('Matching players with a similar rating.'))]),
        actions: [
          TextButton(
            onPressed: () {
              _cancelSearch = true;
              svc.cancelQueue();
              Navigator.pop(ctx);
            },
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    String? id;
    try {
      id = await future;
    } on OnlineException catch (e) {
      if (mounted) showToast(context, e.message);
    } catch (e) {
      if (mounted) showToast(context, '$e');
    }
    if (!mounted) return;
    if (!_cancelSearch) Navigator.of(context, rootNavigator: true).pop();
    if (id != null && !_cancelSearch) {
      await _openMatch(id);
    } else if (!_cancelSearch) {
      showToast(context, 'No opponent found. Try again or create a private room.');
    }
  }

  Future<void> _createRoom({Friend? invite}) async {
    final svc = ref.read(onlineServiceProvider);
    final p = ref.read(profileProvider);
    final t = _tcs[tc];
    final r = await _guard(() => svc.createRoom(name: p.name, rating: p.rating, baseMs: t.$2, incMs: t.$3));
    if (r == null || !mounted) return;
    if (invite?.uid != null) {
      try {
        await svc.inviteFriend(invite!.uid!, r.matchId, p.name);
      } catch (_) {}
    }
    final matchId = r.matchId;
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Private room'),
        content: StreamBuilder<OnlineMatch?>(
          stream: svc.watchMatch(matchId),
          builder: (c, snap) {
            final m = snap.data;
            if (m != null && m.status == 'active') {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (Navigator.of(ctx).canPop()) Navigator.of(ctx).pop();
              });
            }
            return Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Share this code with your friend:'),
              const SizedBox(height: 10),
              GoldText(r.code, size: 34, letterSpacing: 8),
              TextButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: 'Join my Chess Royale 3D game with code ${r.code}'));
                  showToast(context, 'Invite copied');
                },
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Copy invite'),
              ),
              const SizedBox(height: 6),
              const Row(mainAxisSize: MainAxisSize.min, children: [SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)), SizedBox(width: 10), Text('Waiting for opponent…')]),
            ]);
          },
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
      ),
    );
    if (!mounted) return;
    final m = await svc.getMatch(matchId);
    if (m != null && m.status == 'active') await _openMatch(matchId);
  }

  Future<void> _joinRoom() async {
    final svc = ref.read(onlineServiceProvider);
    final p = ref.read(profileProvider);
    if (code.text.trim().length < 4) {
      showToast(context, 'Enter the room code.');
      return;
    }
    final id = await _guard(() => svc.joinRoom(code: code.text, name: p.name, rating: p.rating));
    if (id != null) await _openMatch(id);
  }

  Future<void> _addFriend() async {
    final svc = ref.read(onlineServiceProvider);
    final prof = await _guard(() => svc.findByCode(friendCode.text));
    if (prof == null) {
      if (mounted) showToast(context, 'No player with that friend code.');
      return;
    }
    await ref.read(friendRepoProvider).save(Friend(id: prof.uid, name: prof.name, uid: prof.uid, rating: prof.rating));
    friendCode.clear();
    _loadFriends();
  }

  @override
  Widget build(BuildContext context) {
    final svc = ref.watch(onlineServiceProvider);
    final profile = ref.watch(profileProvider);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('ONLINE MULTIPLAYER')),
      body: RoyalBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 60, 16, 28),
            children: [
              if (!svc.available)
                GlassCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Row(children: [Icon(Icons.cloud_off, color: AppColors.royalGold), SizedBox(width: 10), Text('Online play is not configured', style: TextStyle(fontWeight: FontWeight.w900))]),
                    const SizedBox(height: 8),
                    Text(
                        'This build has no Firebase project attached, so everything else (AI, two-player, puzzles, lessons) works offline.\n\nTo enable online play add android/app/google-services.json, deploy the Cloud Functions and Firestore rules (see README) and rebuild.',
                        style: TextStyle(height: 1.35, color: inkColor(context).withAlpha(200))),
                  ]),
                )
              else ...[
                _accountCard(svc, profile),
                const SectionTitle('Time control'),
                Wrap(spacing: 8, children: [
                  for (var i = 0; i < _tcs.length; i++)
                    ChoiceChip(label: Text(_tcs[i].$1), selected: tc == i, onSelected: (_) => setState(() => tc = i), selectedColor: AppColors.royalGold, labelStyle: TextStyle(color: tc == i ? const Color(0xFF2B1D05) : inkColor(context), fontWeight: FontWeight.w700)),
                ]),
                const SectionTitle('Play'),
                GlossyButton(label: 'QUICK MATCH', subtitle: 'Matchmaking by rating', icon: Icons.bolt, style: GlossStyle.gold, onPressed: busy ? null : _quickMatch),
                const SizedBox(height: 10),
                GlossyButton(label: 'CREATE PRIVATE ROOM', icon: Icons.meeting_room, onPressed: busy ? null : () => _createRoom()),
                const SizedBox(height: 10),
                GlassCard(
                  child: Row(children: [
                    Expanded(
                      child: TextField(
                        controller: code,
                        textCapitalization: TextCapitalization.characters,
                        maxLength: 8,
                        decoration: const InputDecoration(counterText: '', labelText: 'Room code', prefixIcon: Icon(Icons.vpn_key, color: AppColors.royalGold)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(width: 120, child: GlossyButton(label: 'JOIN', compact: true, onPressed: busy ? null : _joinRoom)),
                  ]),
                ),
                const SectionTitle('Friends'),
                GlassCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (myCode != null && myCode!.isNotEmpty)
                      Row(children: [
                        const Text('Your friend code:  '),
                        Text(myCode!, style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3, color: AppColors.champagne)),
                        IconButton(
                          icon: const Icon(Icons.copy, size: 18),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: myCode!));
                            showToast(context, 'Friend code copied');
                          },
                        ),
                      ]),
                    Row(children: [
                      Expanded(child: TextField(controller: friendCode, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'Add friend by code'))),
                      IconButton(onPressed: busy ? null : _addFriend, icon: const Icon(Icons.person_add, color: AppColors.royalGold)),
                    ]),
                    for (final f in friends)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const AvatarBadge(index: 1, size: 38),
                        title: Text(f.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text('Rating ${f.rating}'),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(tooltip: 'Invite to a game', icon: const Icon(Icons.send, color: AppColors.champagne), onPressed: busy ? null : () => _createRoom(invite: f)),
                          IconButton(
                            tooltip: 'Remove',
                            icon: const Icon(Icons.close),
                            onPressed: () async {
                              await ref.read(friendRepoProvider).remove(f.id);
                              _loadFriends();
                            },
                          ),
                        ]),
                      ),
                  ]),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _accountCard(OnlineService svc, UserProfile profile) {
    final signedIn = svc.isSignedIn;
    final user = svc.user;
    return GlassCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          AvatarBadge(index: profile.avatar, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(profile.name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              Text(!signedIn ? 'Playing offline — sign in for online games' : (user?.isAnonymous == true ? 'Guest account' : '${user?.email}'),
                  style: TextStyle(fontSize: 12, color: inkColor(context).withAlpha(170))),
              if (myProfile != null) Text('Online rating ${myProfile!.rating} · ${myProfile!.games} games', style: const TextStyle(fontSize: 12, color: AppColors.royalGold)),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        if (!signedIn) ...[
          TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
          TextField(controller: pass, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: GlossyButton(label: 'SIGN IN', compact: true, onPressed: busy ? null : () => _guard(() => svc.signInWithEmail(email.text, pass.text)))),
            const SizedBox(width: 8),
            Expanded(child: GlossyButton(label: 'REGISTER', compact: true, onPressed: busy ? null : () => _guard(() => svc.registerWithEmail(email.text, pass.text)))),
          ]),
          const SizedBox(height: 8),
          GlossyButton(
            label: 'CONTINUE AS GUEST',
            compact: true,
            style: GlossStyle.emerald,
            onPressed: busy
                ? null
                : () async {
                    await _guard(() => svc.ensureSignedIn());
                    _loadProfile();
                    if (mounted) setState(() {});
                  },
          ),
        ] else
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () async {
                await svc.signOut();
                if (mounted) setState(() => myProfile = null);
              },
              icon: const Icon(Icons.logout, size: 18),
              label: const Text('Sign out'),
            ),
          ),
      ]),
    );
  }
}
