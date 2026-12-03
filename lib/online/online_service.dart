import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'online_models.dart';

/// Firebase-backed online play. Every state-changing action goes through a
/// Cloud Function so the server validates moves, clocks and results.
/// When Firebase is not configured the service reports `available == false`
/// and the rest of the app keeps working offline.
class OnlineService {
  bool available = false;
  String? initError;

  Future<void> init() async {
    try {
      await Firebase.initializeApp();
      available = true;
    } catch (e) {
      available = false;
      initError = e.toString();
    }
  }

  void _require() {
    if (!available) {
      throw OnlineException(
          'Online play is not configured. Add android/app/google-services.json (see README) and rebuild.');
    }
  }

  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _db => FirebaseFirestore.instance;
  FirebaseFunctions get _fn => FirebaseFunctions.instance;

  User? get user => available ? _auth.currentUser : null;
  String? get uid => user?.uid;
  bool get isSignedIn => user != null;

  Stream<User?> authChanges() => available ? _auth.authStateChanges() : Stream<User?>.empty();

  // ---------------------------------------------------------------- auth

  Future<User> ensureSignedIn() async {
    _require();
    final u = _auth.currentUser;
    if (u != null) return u;
    final c = await _auth.signInAnonymously();
    return c.user!;
  }

  Future<void> signInWithEmail(String email, String password) async {
    _require();
    try {
      await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
    } on FirebaseAuthException catch (e) {
      throw OnlineException(e.message ?? e.code);
    }
  }

  Future<void> registerWithEmail(String email, String password) async {
    _require();
    try {
      final cur = _auth.currentUser;
      if (cur != null && cur.isAnonymous) {
        // Upgrade the anonymous account so history and rating are kept.
        await cur.linkWithCredential(EmailAuthProvider.credential(email: email.trim(), password: password));
      } else {
        await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
      }
    } on FirebaseAuthException catch (e) {
      throw OnlineException(e.message ?? e.code);
    }
  }

  Future<void> signOut() async {
    if (available) await _auth.signOut();
  }

  // ------------------------------------------------------------ profiles

  Future<OnlineProfile> ensureProfile(String name) async {
    await ensureSignedIn();
    final r = await _call('ensureProfile', {'name': name});
    return OnlineProfile.fromMap(uid!, Map<String, dynamic>.from(r as Map));
  }

  Future<OnlineProfile?> profileOf(String uid) async {
    _require();
    final d = await _db.collection('profiles').doc(uid).get();
    if (!d.exists) return null;
    return OnlineProfile.fromMap(uid, d.data()!);
  }

  Future<OnlineProfile?> findByCode(String code) async {
    _require();
    final q = await _db
        .collection('profiles')
        .where('friendCode', isEqualTo: code.trim().toUpperCase())
        .limit(1)
        .get();
    if (q.docs.isEmpty) return null;
    return OnlineProfile.fromMap(q.docs.first.id, q.docs.first.data());
  }

  Future<void> registerPushToken() async {
    if (!available || uid == null) return;
    try {
      final settings = await FirebaseMessaging.instance.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        await _db.collection('profiles').doc(uid).set({'fcmToken': token}, SetOptions(merge: true));
      }
    } catch (_) {}
  }

  // --------------------------------------------------------- matchmaking

  Future<dynamic> _call(String name, Map<String, dynamic> data) async {
    _require();
    try {
      final res = await _fn.httpsCallable(name).call<dynamic>(data);
      return res.data;
    } on FirebaseFunctionsException catch (e) {
      throw OnlineException(e.message ?? e.code);
    }
  }

  /// Joins the queue and resolves with a match id once an opponent is found.
  Future<String?> findMatch({required String name, required int rating, int baseMs = 0, int incMs = 0, Duration timeout = const Duration(seconds: 90)}) async {
    await ensureSignedIn();
    final r = await _call('joinQueue', {'name': name, 'rating': rating, 'baseMs': baseMs, 'incMs': incMs});
    final map = Map<String, dynamic>.from(r as Map);
    if (map['matchId'] != null) return map['matchId'] as String;
    final doc = _db.collection('matchmaking').doc(uid);
    final completer = Completer<String?>();
    late StreamSubscription<DocumentSnapshot<Map<String, dynamic>>> sub;
    sub = doc.snapshots().listen((s) {
      final id = s.data()?['matchId'] as String?;
      if (id != null && !completer.isCompleted) completer.complete(id);
    });
    String? result;
    try {
      result = await completer.future.timeout(timeout, onTimeout: () => null);
    } finally {
      await sub.cancel();
    }
    if (result == null) await cancelQueue();
    return result;
  }

  Future<void> cancelQueue() async {
    if (!available || uid == null) return;
    try {
      await _call('leaveQueue', {});
    } catch (_) {}
  }

  Future<({String matchId, String code})> createRoom({required String name, required int rating, int baseMs = 0, int incMs = 0}) async {
    await ensureSignedIn();
    final r = Map<String, dynamic>.from(await _call('createRoom', {'name': name, 'rating': rating, 'baseMs': baseMs, 'incMs': incMs}) as Map);
    return (matchId: r['matchId'] as String, code: r['code'] as String);
  }

  Future<String> joinRoom({required String code, required String name, required int rating}) async {
    await ensureSignedIn();
    final r = Map<String, dynamic>.from(await _call('joinRoom', {'code': code.trim().toUpperCase(), 'name': name, 'rating': rating}) as Map);
    return r['matchId'] as String;
  }

  Future<void> inviteFriend(String friendUid, String matchId, String fromName) =>
      _call('inviteFriend', {'friendUid': friendUid, 'matchId': matchId, 'fromName': fromName});

  /// Cloud backup of a finished offline game (history sync).
  Future<void> backupGame(String id, Map<String, Object?> data) async {
    if (!available || uid == null) return;
    await _db.collection('users').doc(uid).collection('games').doc(id).set(data, SetOptions(merge: true));
  }

  // ------------------------------------------------------------- matches

  Stream<OnlineMatch?> watchMatch(String id) {
    if (!available) return Stream<OnlineMatch?>.empty();
    return _db.collection('matches').doc(id).snapshots().map((s) {
      final d = s.data();
      return d == null ? null : OnlineMatch.fromMap(s.id, d);
    });
  }

  Future<OnlineMatch?> getMatch(String id) async {
    _require();
    final s = await _db.collection('matches').doc(id).get();
    final d = s.data();
    return d == null ? null : OnlineMatch.fromMap(s.id, d);
  }

  /// [ply] is the number of moves already played; the server rejects stale or
  /// duplicate submissions.
  Future<void> submitMove(String matchId, String uci, int ply) =>
      _call('submitMove', {'matchId': matchId, 'uci': uci, 'ply': ply});

  Future<void> resign(String matchId) => _call('resignMatch', {'matchId': matchId});
  Future<void> offerDraw(String matchId) => _call('offerDraw', {'matchId': matchId});
  Future<void> respondDraw(String matchId, bool accept) => _call('respondDraw', {'matchId': matchId, 'accept': accept});
  Future<void> claimTimeout(String matchId) => _call('claimTimeout', {'matchId': matchId});
  Future<void> requestRematch(String matchId) => _call('requestRematch', {'matchId': matchId});
}
