/**
 * Chess Royale 3D - server-authoritative online play.
 * Every state change (moves, resignations, draws, clocks, ratings) happens here;
 * Firestore rules forbid clients from writing to `matches` directly.
 */
import { initializeApp } from "firebase-admin/app";
import { FieldValue, getFirestore, Timestamp, Transaction } from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { Chess } from "chess.js";

initializeApp();
const db = getFirestore();

const START_FEN = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";
const CODE_CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";

type Callable = { auth?: { uid: string } | undefined; data: any };

function uidOf(req: Callable): string {
  if (!req.auth) throw new HttpsError("unauthenticated", "Sign in first.");
  return req.auth.uid;
}

function randomCode(n = 6): string {
  let s = "";
  for (let i = 0; i < n; i++) s += CODE_CHARS[Math.floor(Math.random() * CODE_CHARS.length)];
  return s;
}

function cleanName(v: unknown): string {
  const s = String(v ?? "Player").replace(/[^\p{L}\p{N} _.-]/gu, "").trim().slice(0, 18);
  return s.length ? s : "Player";
}

/** Rebuilds the full game (including repetition history) from the stored move list. */
function replay(moves: string[]): Chess {
  const chess = new Chess();
  for (const m of moves) {
    chess.move({ from: m.slice(0, 2), to: m.slice(2, 4), promotion: m.length > 4 ? m[4] : undefined });
  }
  return chess;
}

function eloDelta(me: number, opp: number, score: number, games: number): number {
  const k = games < 30 ? 40 : 24;
  const expected = 1 / (1 + Math.pow(10, (opp - me) / 400));
  return Math.round(k * (score - expected));
}

async function profileOf(uid: string): Promise<{ rating: number; games: number; wins: number; name: string }> {
  const snap = await db.collection("profiles").doc(uid).get();
  const d = snap.data() ?? {};
  return { rating: d.rating ?? 1200, games: d.games ?? 0, wins: d.wins ?? 0, name: d.name ?? "Player" };
}

/** Writes the final result, updates both ratings atomically. */
async function finishMatch(tx: Transaction, ref: FirebaseFirestore.DocumentReference, m: any, result: string, termination: string, extra: any = {}) {
  // NOTE: Firestore requires every read in a transaction to happen before the first write.
  const wRef = db.collection("profiles").doc(m.whiteUid);
  const bRef = db.collection("profiles").doc(m.blackUid);
  const [w, b] = await Promise.all([tx.get(wRef), tx.get(bRef)]);
  const wd = w.data() ?? {};
  const bd = b.data() ?? {};
  const wr = wd.rating ?? 1200, br = bd.rating ?? 1200;
  const wg = wd.games ?? 0, bg = bd.games ?? 0;
  const ws = result === "1-0" ? 1 : result === "0-1" ? 0 : 0.5;
  const wDelta = eloDelta(wr, br, ws, wg);
  const bDelta = eloDelta(br, wr, 1 - ws, bg);
  tx.set(wRef, { rating: Math.max(100, wr + wDelta), games: wg + 1, wins: (wd.wins ?? 0) + (ws === 1 ? 1 : 0) }, { merge: true });
  tx.set(bRef, { rating: Math.max(100, br + bDelta), games: bg + 1, wins: (bd.wins ?? 0) + (ws === 0 ? 1 : 0) }, { merge: true });
  tx.update(ref, {
    status: "finished",
    result,
    termination,
    whiteDelta: wDelta,
    blackDelta: bDelta,
    drawOfferBy: "",
    finishedAt: FieldValue.serverTimestamp(),
    ...extra,
  });
}

function newMatchDoc(white: any, black: any, baseMs: number, incMs: number, extra: any = {}) {
  return {
    whiteUid: white.uid, whiteName: white.name, whiteRating: white.rating,
    blackUid: black?.uid ?? "", blackName: black?.name ?? "", blackRating: black?.rating ?? 1200,
    baseMs, incMs, whiteMs: baseMs, blackMs: baseMs,
    fen: START_FEN, moves: [] as string[],
    status: black ? "active" : "waiting", result: "*", termination: "",
    drawOfferBy: "", rematchBy: "", rematchMatchId: "",
    lastMoveAt: FieldValue.serverTimestamp(),
    createdAt: FieldValue.serverTimestamp(),
    players: black ? [white.uid, black.uid] : [white.uid],
    ...extra,
  };
}

// ---------------------------------------------------------------- profiles

export const ensureProfile = onCall(async (req) => {
  const uid = uidOf(req);
  const ref = db.collection("profiles").doc(uid);
  const snap = await ref.get();
  if (!snap.exists) {
    let code = randomCode();
    for (let i = 0; i < 5; i++) {
      const q = await db.collection("profiles").where("friendCode", "==", code).limit(1).get();
      if (q.empty) break;
      code = randomCode();
    }
    await ref.set({ name: cleanName(req.data?.name), rating: 1200, games: 0, wins: 0, friendCode: code, createdAt: FieldValue.serverTimestamp() });
  } else if (req.data?.name) {
    await ref.set({ name: cleanName(req.data.name) }, { merge: true });
  }
  return (await ref.get()).data();
});

// -------------------------------------------------------------- matchmaking

export const joinQueue = onCall(async (req) => {
  const uid = uidOf(req);
  const name = cleanName(req.data?.name);
  const baseMs = Math.max(0, Math.min(3600000, Number(req.data?.baseMs ?? 0)));
  const incMs = Math.max(0, Math.min(60000, Number(req.data?.incMs ?? 0)));
  const prof = await profileOf(uid);
  const rating = prof.rating;
  const queue = db.collection("matchmaking");
  return db.runTransaction(async (tx) => {
    const waiting = await tx.get(queue.where("baseMs", "==", baseMs).where("incMs", "==", incMs).orderBy("createdAt").limit(20));
    const cand = waiting.docs.find((d) => d.id !== uid && !d.data().matchId && Math.abs((d.data().rating ?? 1200) - rating) <= 300 + Math.floor((Date.now() - (d.data().createdAt as Timestamp).toMillis()) / 1000) * 10);
    if (cand) {
      const o = cand.data();
      const iAmWhite = Math.random() < 0.5;
      const me = { uid, name, rating };
      const other = { uid: cand.id, name: o.name, rating: o.rating };
      const white = iAmWhite ? me : other;
      const black = iAmWhite ? other : me;
      const ref = db.collection("matches").doc();
      tx.set(ref, newMatchDoc(white, black, baseMs, incMs));
      tx.update(cand.ref, { matchId: ref.id });
      return { matchId: ref.id };
    }
    tx.set(queue.doc(uid), { uid, name, rating, baseMs, incMs, createdAt: FieldValue.serverTimestamp(), matchId: null });
    return { queued: true };
  });
});

export const leaveQueue = onCall(async (req) => {
  const uid = uidOf(req);
  await db.collection("matchmaking").doc(uid).delete();
  return { ok: true };
});

// ------------------------------------------------------------ private rooms

export const createRoom = onCall(async (req) => {
  const uid = uidOf(req);
  const prof = await profileOf(uid);
  const baseMs = Math.max(0, Math.min(3600000, Number(req.data?.baseMs ?? 0)));
  const incMs = Math.max(0, Math.min(60000, Number(req.data?.incMs ?? 0)));
  const code = randomCode(6);
  const ref = db.collection("matches").doc();
  const white = Math.random() < 0.5;
  const me = { uid, name: cleanName(req.data?.name ?? prof.name), rating: prof.rating };
  const doc: any = newMatchDoc(me, null, baseMs, incMs, { code });
  if (!white) {
    // Host plays black: store host in black slot and leave white empty.
    doc.whiteUid = ""; doc.whiteName = ""; doc.whiteRating = 1200;
    doc.blackUid = uid; doc.blackName = me.name; doc.blackRating = me.rating;
  }
  await ref.set(doc);
  return { matchId: ref.id, code };
});

export const joinRoom = onCall(async (req) => {
  const uid = uidOf(req);
  const code = String(req.data?.code ?? "").toUpperCase().trim();
  const prof = await profileOf(uid);
  const name = cleanName(req.data?.name ?? prof.name);
  const q = await db.collection("matches").where("code", "==", code).where("status", "==", "waiting").limit(1).get();
  if (q.empty) throw new HttpsError("not-found", "Room not found or already started.");
  const ref = q.docs[0].ref;
  await db.runTransaction(async (tx) => {
    const s = await tx.get(ref);
    const m = s.data() as any;
    if (m.status !== "waiting") throw new HttpsError("failed-precondition", "Room already started.");
    if (m.whiteUid === uid || m.blackUid === uid) throw new HttpsError("failed-precondition", "You created this room.");
    const upd: any = { status: "active", lastMoveAt: FieldValue.serverTimestamp(), players: [m.whiteUid || uid, m.blackUid || uid] };
    if (!m.whiteUid) { upd.whiteUid = uid; upd.whiteName = name; upd.whiteRating = prof.rating; }
    else { upd.blackUid = uid; upd.blackName = name; upd.blackRating = prof.rating; }
    tx.update(ref, upd);
  });
  return { matchId: ref.id };
});

export const inviteFriend = onCall(async (req) => {
  const uid = uidOf(req);
  const friendUid = String(req.data?.friendUid ?? "");
  const matchId = String(req.data?.matchId ?? "");
  const match = (await db.collection("matches").doc(matchId).get()).data();
  if (!match || !(match.players ?? []).includes(uid)) throw new HttpsError("permission-denied", "Not your match.");
  const friend = (await db.collection("profiles").doc(friendUid).get()).data();
  if (friend?.fcmToken) {
    await getMessaging().send({
      token: friend.fcmToken,
      notification: { title: "Chess Royale 3D", body: `${cleanName(req.data?.fromName)} invites you to a game. Room code: ${match.code}` },
      data: { type: "invite", matchId, code: String(match.code ?? "") },
    });
  }
  return { ok: true };
});

// -------------------------------------------------------------------- moves

export const submitMove = onCall(async (req) => {
  const uid = uidOf(req);
  const matchId = String(req.data?.matchId ?? "");
  const uci = String(req.data?.uci ?? "");
  const ply = Number(req.data?.ply);
  if (!/^[a-h][1-8][a-h][1-8][qrbn]?$/.test(uci)) throw new HttpsError("invalid-argument", "Malformed move.");
  const ref = db.collection("matches").doc(matchId);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const m = snap.data() as any;
    if (!m) throw new HttpsError("not-found", "Match not found.");
    if (m.status !== "active") throw new HttpsError("failed-precondition", "Match is not active.");
    const color = uid === m.whiteUid ? "w" : uid === m.blackUid ? "b" : "";
    if (!color) throw new HttpsError("permission-denied", "You are not a player in this match.");
    const moves: string[] = m.moves ?? [];
    if (ply !== moves.length) throw new HttpsError("failed-precondition", "Stale or duplicate move.");
    const chess = replay(moves);
    if (chess.turn() !== color) throw new HttpsError("failed-precondition", "Not your turn.");

    // Clock handling (server time).
    const now = Date.now();
    const last = (m.lastMoveAt as Timestamp)?.toMillis?.() ?? now;
    let whiteMs = m.whiteMs, blackMs = m.blackMs;
    const timed = m.baseMs > 0;
    if (timed && moves.length > 0) {
      const spent = Math.max(0, now - last);
      if (color === "w") whiteMs -= spent; else blackMs -= spent;
      if ((color === "w" ? whiteMs : blackMs) <= 0) {
        await finishMatch(tx, ref, m, color === "w" ? "0-1" : "1-0", "timeout", { whiteMs: Math.max(0, whiteMs), blackMs: Math.max(0, blackMs) });
        return;
      }
    }

    try {
      chess.move({ from: uci.slice(0, 2), to: uci.slice(2, 4), promotion: uci.length > 4 ? uci[4] : undefined });
    } catch {
      throw new HttpsError("invalid-argument", "Illegal move.");
    }
    if (timed && moves.length > 0) {
      if (color === "w") whiteMs += m.incMs; else blackMs += m.incMs;
    }
    const newMoves = [...moves, uci];
    const update: any = {
      moves: newMoves, fen: chess.fen(), whiteMs, blackMs,
      lastMoveAt: FieldValue.serverTimestamp(), drawOfferBy: "",
    };

    let result = "", term = "";
    if (chess.isCheckmate()) { result = color === "w" ? "1-0" : "0-1"; term = "checkmate"; }
    else if (chess.isStalemate()) { result = "1/2-1/2"; term = "stalemate"; }
    else if (chess.isInsufficientMaterial()) { result = "1/2-1/2"; term = "insufficient"; }
    else if (countRepetitions(newMoves) >= 5) { result = "1/2-1/2"; term = "repetition"; }
    else if (Number(chess.fen().split(" ")[4]) >= 150) { result = "1/2-1/2"; term = "agreement"; }
    if (result) await finishMatch(tx, ref, m, result, term, update);
    else tx.update(ref, update);
  });
  return { ok: true };
});

function countRepetitions(moves: string[]): number {
  const chess = new Chess();
  const seen = new Map<string, number>();
  const key = () => chess.fen().split(" ").slice(0, 4).join(" ");
  seen.set(key(), 1);
  let max = 1;
  for (const m of moves) {
    chess.move({ from: m.slice(0, 2), to: m.slice(2, 4), promotion: m.length > 4 ? m[4] : undefined });
    const k = key();
    const c = (seen.get(k) ?? 0) + 1;
    seen.set(k, c);
    max = Math.max(max, c);
  }
  return max;
}

async function activeMatchFor(tx: Transaction, ref: FirebaseFirestore.DocumentReference, uid: string) {
  const s = await tx.get(ref);
  const m = s.data() as any;
  if (!m) throw new HttpsError("not-found", "Match not found.");
  if (uid !== m.whiteUid && uid !== m.blackUid) throw new HttpsError("permission-denied", "Not your match.");
  return m;
}

export const resignMatch = onCall(async (req) => {
  const uid = uidOf(req);
  const ref = db.collection("matches").doc(String(req.data?.matchId));
  await db.runTransaction(async (tx) => {
    const m = await activeMatchFor(tx, ref, uid);
    if (m.status !== "active") return;
    await finishMatch(tx, ref, m, uid === m.whiteUid ? "0-1" : "1-0", "resignation");
  });
  return { ok: true };
});

export const offerDraw = onCall(async (req) => {
  const uid = uidOf(req);
  const ref = db.collection("matches").doc(String(req.data?.matchId));
  await db.runTransaction(async (tx) => {
    const m = await activeMatchFor(tx, ref, uid);
    if (m.status !== "active") throw new HttpsError("failed-precondition", "Match is not active.");
    // Claimable draws (threefold / fifty-move) are accepted immediately.
    const chess = replay(m.moves ?? []);
    if (chess.isThreefoldRepetition() || Number(chess.fen().split(" ")[4]) >= 100) {
      await finishMatch(tx, ref, m, "1/2-1/2", "agreement");
      return;
    }
    tx.update(ref, { drawOfferBy: uid });
  });
  return { ok: true };
});

export const respondDraw = onCall(async (req) => {
  const uid = uidOf(req);
  const ref = db.collection("matches").doc(String(req.data?.matchId));
  const accept = !!req.data?.accept;
  await db.runTransaction(async (tx) => {
    const m = await activeMatchFor(tx, ref, uid);
    if (m.status !== "active" || !m.drawOfferBy || m.drawOfferBy === uid) return;
    if (accept) await finishMatch(tx, ref, m, "1/2-1/2", "agreement");
    else tx.update(ref, { drawOfferBy: "" });
  });
  return { ok: true };
});

export const claimTimeout = onCall(async (req) => {
  const uid = uidOf(req);
  const ref = db.collection("matches").doc(String(req.data?.matchId));
  await db.runTransaction(async (tx) => {
    const m = await activeMatchFor(tx, ref, uid);
    if (m.status !== "active" || !(m.baseMs > 0) || (m.moves ?? []).length < 1) return;
    const chess = replay(m.moves ?? []);
    const turn = chess.turn();
    const last = (m.lastMoveAt as Timestamp)?.toMillis?.() ?? Date.now();
    const remaining = (turn === "w" ? m.whiteMs : m.blackMs) - Math.max(0, Date.now() - last);
    if (remaining > 500) throw new HttpsError("failed-precondition", "Opponent still has time.");
    await finishMatch(tx, ref, m, turn === "w" ? "0-1" : "1-0", "timeout");
  });
  return { ok: true };
});

export const requestRematch = onCall(async (req) => {
  const uid = uidOf(req);
  const ref = db.collection("matches").doc(String(req.data?.matchId));
  await db.runTransaction(async (tx) => {
    const m = await activeMatchFor(tx, ref, uid);
    if (m.status !== "finished") throw new HttpsError("failed-precondition", "Match is not finished.");
    if (m.rematchMatchId) return;
    if (m.rematchBy && m.rematchBy !== uid) {
      const next = db.collection("matches").doc();
      const white = { uid: m.blackUid, name: m.blackName, rating: m.blackRating };
      const black = { uid: m.whiteUid, name: m.whiteName, rating: m.whiteRating };
      tx.set(next, newMatchDoc(white, black, m.baseMs, m.incMs));
      tx.update(ref, { rematchMatchId: next.id });
    } else {
      tx.update(ref, { rematchBy: uid });
    }
  });
  return { ok: true };
});
