// Host-agnostic relay logic for protocol v1 (protocol/PROTOCOL.md).
//
// Rules this file is built around:
// - No clock, randomness, timers or socket maps of its own: everything comes from RelayDeps, and all
//   per-socket state lives in Conn.getState()/setState() so it survives hibernation.
// - A `loc`, `share_key` or `key_req` is forwarded only after asking the store, for this very message,
//   whether sender and recipient are matched. Nothing is cached.
// - Nothing about a location message is stored or logged. onEvent receives counter names and error
//   codes only, never user content.

import { b64urlDecode, b64urlEncode, isB64url, isB64urlOfLength } from './b64url';
import { signedBytes, verifyEd25519, type Verify } from './ed25519';
import { generateId, isValidId } from './ids';
import {
  DEFAULT_LIMITS,
  type AppInfo,
  type Clock,
  type Conn,
  type Conns,
  type ConnState,
  type Limits,
  type RandomBytes,
  type Store,
} from './types';

export const PROTOCOL_VERSION = 1;
/** Versions accepted on input. Keep the previous one when a new one is added (spec 1). */
export const SUPPORTED_VERSIONS: readonly number[] = [1];
const MIN_VERSION = Math.min(...SUPPORTED_VERSIONS);
const MAX_VERSION = Math.max(...SUPPORTED_VERSIONS);

export const CLOSE = {
  normal: 1000,
  version: 4001,
  auth: 4002,
  replaced: 4003,
  policy: 4008,
  handshakeTimeout: 4009,
} as const;

const DAY_MS = 24 * 60 * 60 * 1000;

/**
 * Public key used for `auth` with an id that does not exist, so that an unknown id takes the same
 * path (one import + one verify) as a wrong signature. RFC 8032 test 1 public key; nobody has an
 * account with it, and the outcome is discarded anyway.
 */
const DUMMY_PUBLIC_KEY = b64urlDecode('11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo')!;

export interface RelayDeps {
  store: Store;
  conns: Conns;
  clock: Clock;
  random: RandomBytes;
  app: AppInfo;
  limits?: Partial<Limits>;
  /** Signature check; defaults to WebCrypto Ed25519. */
  verify?: Verify;
  /** Counter names and error codes only. Never called with user content. */
  onEvent?: (name: string) => void;
}

type Msg = Record<string, unknown>;

type Outcome = { err: string } | { ok: Record<string, unknown>; then?: () => void };

const OK: Outcome = { ok: {} };

function isPlainObject(x: unknown): x is Msg {
  return typeof x === 'object' && x !== null && !Array.isArray(x);
}

function utf8Length(s: string): number {
  let n = 0;
  for (let i = 0; i < s.length; i++) {
    const c = s.charCodeAt(i);
    if (c < 0x80) n += 1;
    else if (c < 0x800) n += 2;
    else if (c >= 0xd800 && c <= 0xdbff && i + 1 < s.length) {
      const d = s.charCodeAt(i + 1);
      if (d >= 0xdc00 && d <= 0xdfff) {
        n += 4;
        i++;
      } else n += 3;
    } else n += 3;
  }
  return n;
}

export class Relay {
  private readonly store: Store;
  private readonly conns: Conns;
  private readonly clock: Clock;
  private readonly random: RandomBytes;
  private readonly app: AppInfo;
  private readonly limits: Limits;
  private readonly verify: Verify;
  private readonly onEvent: (name: string) => void;

  constructor(deps: RelayDeps) {
    this.store = deps.store;
    this.conns = deps.conns;
    this.clock = deps.clock;
    this.random = deps.random;
    this.app = deps.app;
    this.limits = { ...DEFAULT_LIMITS, ...(deps.limits ?? {}) };
    this.verify = deps.verify ?? verifyEd25519;
    this.onEvent = deps.onEvent ?? (() => {});
  }

  // ------------------------------------------------------------------ socket lifecycle

  /** A socket opened. `addressHash` is a salted hash of the network address (never the address). */
  onOpen(conn: Conn, addressHash: string): void {
    const now = this.clock.now();
    const nonce = b64urlEncode(this.random(32));
    conn.setState({ openedAt: now, nonce, addr: addressHash });
    this.onEvent('open');
    this.send(conn, {
      t: 'hello',
      nonce,
      now,
      proto: { min: MIN_VERSION, max: MAX_VERSION },
      app: { min: this.app.min, latest: this.app.latest, url: this.app.url },
    });
  }

  /** A text frame arrived. Async only because signature verification is async. */
  async onMessage(conn: Conn, text: string): Promise<void> {
    try {
      await this.handle(conn, text);
    } catch {
      this.onEvent('error:internal');
    }
  }

  /** The socket closed (from either side) or errored. Idempotent. */
  onClose(conn: Conn): void {
    const st = conn.getState();
    if (!st || st.closed) return;
    this.onEvent('close');
    this.retire(conn, st, true);
  }

  // ------------------------------------------------------------------ frame handling

  private async handle(conn: Conn, text: string): Promise<void> {
    const state = conn.getState();
    if (!state || state.closed) return;

    if (text === 'ping') {
      // Normally answered by the host without waking us; handled here too for hosts that cannot.
      conn.send('pong');
      return;
    }

    if (text.length > this.limits.maxFrameBytes || utf8Length(text) > this.limits.maxFrameBytes) {
      this.refuse(conn, state, 'too_large');
      return;
    }

    let parsed: unknown;
    try {
      parsed = JSON.parse(text);
    } catch {
      this.refuse(conn, state, 'bad_request');
      return;
    }
    if (!isPlainObject(parsed)) {
      this.refuse(conn, state, 'bad_request');
      return;
    }
    const msg = parsed;
    const id = Number.isSafeInteger(msg.id) ? (msg.id as number) : undefined;

    if (!Number.isSafeInteger(msg.v)) {
      this.refuse(conn, state, 'bad_request', id);
      return;
    }
    if (!SUPPORTED_VERSIONS.includes(msg.v as number)) {
      this.onEvent('err:version');
      this.send(conn, { t: 'err', code: 'version', min: MIN_VERSION, max: MAX_VERSION });
      this.closeConn(conn, CLOSE.version, 'version');
      return;
    }
    if (typeof msg.t !== 'string') {
      this.refuse(conn, state, 'bad_request', id);
      return;
    }

    if (!state.userId) {
      await this.handshake(conn, state, msg, id);
      return;
    }

    const me = state.userId;
    const t = msg.t;

    if (t === 'loc') {
      this.loc(conn, state, me, msg);
      return;
    }

    const handler = this.requestHandler(t);
    if (!handler) {
      this.refuse(conn, state, t === 'register' || t === 'auth' ? 'bad_request' : 'unknown_type', id);
      return;
    }
    if (id === undefined) {
      this.refuse(conn, state, 'bad_request');
      return;
    }

    let outcome: Outcome;
    try {
      outcome = handler.call(this, conn, state, me, msg);
    } catch {
      this.onEvent('error:internal');
      outcome = { err: 'internal' };
    }
    if ('err' in outcome) {
      this.onEvent(`err:${outcome.err}`);
      this.send(conn, { t: 'err', re: id, code: outcome.err });
      return;
    }
    this.send(conn, { t: 'ok', re: id, ...outcome.ok });
    outcome.then?.();
  }

  private requestHandler(
    t: string,
  ): ((conn: Conn, state: ConnState, me: string, msg: Msg) => Outcome) | undefined {
    switch (t) {
      case 'req':
        return this.req;
      case 'cancel':
        return this.cancel;
      case 'accept':
        return this.accept;
      case 'reject':
        return this.reject;
      case 'remove':
        return this.remove;
      case 'block':
        return this.block;
      case 'unblock':
        return this.unblock;
      case 'delete_account':
        return this.deleteAccount;
      case 'share_start':
        return this.shareStart;
      case 'key':
        return this.key;
      case 'key_req':
        return this.keyReq;
      case 'share_stop':
        return this.shareStop;
      default:
        return undefined;
    }
  }

  // ------------------------------------------------------------------ handshake (spec 3)

  private async handshake(conn: Conn, state: ConnState, msg: Msg, id: number | undefined): Promise<void> {
    const now = this.clock.now();
    if (now - state.openedAt > this.limits.handshakeMs) {
      this.onEvent('err:handshake_timeout');
      this.closeConn(conn, CLOSE.handshakeTimeout, 'handshake timeout');
      return;
    }
    const t = msg.t;
    if ((t !== 'register' && t !== 'auth') || state.pending) {
      // Before the handshake finishes only register and auth are accepted, one at a time.
      this.refuse(conn, state, 'bad_request', id);
      return;
    }
    const nonce = state.nonce;
    if (id === undefined || !nonce) {
      this.failHandshake(conn, id, 'bad_request', CLOSE.auth);
      return;
    }

    if (t === 'register') {
      const { signPub, encPub, sig } = msg;
      if (!isB64urlOfLength(signPub, 32) || !isB64urlOfLength(encPub, 32) || !isB64urlOfLength(sig, 64)) {
        this.failHandshake(conn, id, 'bad_request', CLOSE.auth);
        return;
      }
      conn.setState({ ...state, pending: true });
      const good = await this.verify(
        b64urlDecode(signPub)!,
        b64urlDecode(sig)!,
        signedBytes('hammasir-v1-register', nonce, signPub, encPub),
      );
      const cur = conn.getState();
      if (!cur || cur.closed) return;
      if (!good) {
        this.failHandshake(conn, id, 'bad_signature', CLOSE.auth);
        return;
      }
      const at = this.clock.now();
      // A device whose first `register` succeeded here but whose `ok` was lost on the way registers
      // again with the same keys. It gets its account back instead of a second one. The signature
      // above proves it holds the signing key; a different encryption key is refused, because the
      // matches of that account hold the old one.
      const known = this.store.getUserBySignPub(signPub);
      if (known) {
        if (known.encPub !== encPub) {
          this.failHandshake(conn, id, 'bad_request', CLOSE.auth);
          return;
        }
        this.onEvent('register:again');
        this.completeHandshake(conn, cur, known.id, id);
        return;
      }
      const userId = this.store.transaction(() => {
        this.store.pruneRate(at - DAY_MS);
        const bucket = `reg:${cur.addr ?? 'none'}`;
        if (!this.takeRate(bucket, this.limits.registersPerWindow, this.limits.registerWindowMs, at)) {
          return undefined;
        }
        let newId = generateId(this.random);
        while (this.store.getUser(newId)) newId = generateId(this.random);
        this.store.insertUser({ id: newId, signPub, encPub, createdAt: at, lastSeenAt: at - (at % DAY_MS) });
        return newId;
      });
      if (!userId) {
        this.failHandshake(conn, id, 'register_limit', CLOSE.policy);
        return;
      }
      this.onEvent('register');
      this.completeHandshake(conn, cur, userId, id);
      return;
    }

    // auth
    const { userId, sig } = msg;
    if (!isValidId(userId) || !isB64urlOfLength(sig, 64)) {
      this.failHandshake(conn, id, 'bad_request', CLOSE.auth);
      return;
    }
    conn.setState({ ...state, pending: true });
    const user = this.store.getUser(userId);
    const pub = user ? b64urlDecode(user.signPub) : undefined;
    // Same work whether or not the id exists.
    const good = await this.verify(
      pub ?? DUMMY_PUBLIC_KEY,
      b64urlDecode(sig)!,
      signedBytes('hammasir-v1-auth', nonce, userId),
    );
    const cur = conn.getState();
    if (!cur || cur.closed) return;
    // One answer for "no such id" and "wrong signature": a different answer would let anyone find
    // out which ids exist (the reason spec 4 gives for `req`). Both close with 4002 either way.
    if (!user || !pub || !good || !this.store.getUser(userId)) {
      this.failHandshake(conn, id, 'unknown_user', CLOSE.auth);
      return;
    }
    this.onEvent('auth');
    this.completeHandshake(conn, cur, userId, id);
  }

  private failHandshake(conn: Conn, id: number | undefined, code: string, closeCode: number): void {
    this.onEvent(`err:${code}`);
    this.send(conn, id === undefined ? { t: 'err', code } : { t: 'err', re: id, code });
    this.closeConn(conn, closeCode, code);
  }

  private completeHandshake(conn: Conn, state: ConnState, userId: string, id: number): void {
    const now = this.clock.now();
    const old = this.conns.byUser(userId);
    const replaced = old !== undefined && old !== conn;
    if (replaced) {
      // The new socket takes over; matches see it as a fresh presence below.
      const os = old.getState();
      old.setState({ openedAt: os?.openedAt ?? now, closed: true });
      this.onEvent('replaced');
      old.close(CLOSE.replaced, 'replaced');
    }
    // Day resolution is enough for last_seen_at; the server keeps no finer record of who was online when.
    this.store.touchUser(userId, now - (now % DAY_MS));
    const next: ConnState = { openedAt: state.openedAt, userId };
    if (state.strikes !== undefined) {
      next.strikes = state.strikes;
      next.strikeAt = state.strikeAt;
    }
    conn.setState(next); // drops nonce, pending and the address hash

    this.send(conn, { t: 'ok', re: id, userId });
    this.send(conn, {
      t: 'state',
      now,
      userId,
      matches: this.store.matchesOf(userId).flatMap((m) => {
        const view = this.matchView(m.userId, m.since);
        return view ? [view] : [];
      }),
      incoming: this.store.incomingRequests(userId).map((r) => ({ from: r.from, at: r.at })),
      blocked: this.store.blockedBy(userId),
      recipients: this.onlineMatchCount(userId),
    });

    for (const m of this.store.matchesOf(userId)) {
      const c = this.conns.byUser(m.userId);
      if (!c) continue;
      this.send(c, { t: 'presence', userId, online: true, sharing: false });
      // After a replacement the number of connected matches did not change for them.
      if (!replaced) this.send(c, { t: 'recipients', online: this.onlineMatchCount(m.userId) });
    }
  }

  // ------------------------------------------------------------------ matching (spec 4)

  private req(_conn: Conn, _state: ConnState, me: string, msg: Msg): Outcome {
    const to = msg.to;
    if (!isValidId(to)) return { err: 'bad_id' };
    if (to === me) return { err: 'self' };
    if (this.store.matchSince(me, to) !== undefined) return { err: 'already_matched' };
    if (this.store.countMatches(me) >= this.limits.maxMatches) return { err: 'match_limit' };
    const now = this.clock.now();
    return this.store.transaction((): Outcome => {
      if (!this.takeRate(`req:${me}`, this.limits.reqPerWindow, this.limits.reqWindowMs, now)) {
        return { err: 'rate_limited' };
      }
      // From here on the reply is the same bytes whatever the outcome, and the same reads are made
      // for every target: does it exist, has it blocked me, have I blocked it, was it already asked,
      // has it asked me.
      const exists = this.store.getUser(to) !== undefined;
      const blockedByTarget = this.store.isBlocked(to, me);
      const blockedByMe = this.store.isBlocked(me, to);
      const alreadyAsked = this.store.hasRequest(me, to);
      const crossing = this.store.hasRequest(to, me);
      const targetFull = this.store.countMatches(to) >= this.limits.maxMatches;

      let then: (() => void) | undefined;
      if (exists && !blockedByTarget && !blockedByMe) {
        if (crossing) {
          if (!targetFull) {
            this.store.deleteRequest(to, me);
            this.store.deleteRequest(me, to);
            this.store.insertMatch(me, to, now);
            then = () => this.announceMatch(me, to);
          }
          // Target full: nothing happens now; its pending request stays and can be accepted later.
        } else if (!alreadyAsked) {
          this.store.insertRequest(me, to, now);
          then = () => {
            const c = this.conns.byUser(to);
            if (c) this.send(c, { t: 'request', from: me, at: now });
          };
        }
      }
      return then ? { ok: {}, then } : OK;
    });
  }

  private cancel(_conn: Conn, _state: ConnState, me: string, msg: Msg): Outcome {
    const to = msg.to;
    if (!isValidId(to)) return { err: 'bad_id' };
    const deleted = this.store.deleteRequest(me, to);
    if (!deleted) return OK;
    return {
      ok: {},
      then: () => {
        const c = this.conns.byUser(to);
        if (c) this.send(c, { t: 'request_gone', from: me });
      },
    };
  }

  private accept(_conn: Conn, _state: ConnState, me: string, msg: Msg): Outcome {
    const from = msg.from;
    if (!isValidId(from)) return { err: 'bad_id' };
    const now = this.clock.now();
    return this.store.transaction((): Outcome => {
      if (from === me || !this.store.hasRequest(from, me) || !this.store.getUser(from)) {
        return { err: 'no_request' };
      }
      if (this.store.matchSince(me, from) !== undefined) {
        this.store.deleteRequest(from, me);
        return { err: 'no_request' };
      }
      if (
        this.store.countMatches(me) >= this.limits.maxMatches ||
        this.store.countMatches(from) >= this.limits.maxMatches
      ) {
        return { err: 'match_limit' };
      }
      this.store.deleteRequest(from, me);
      this.store.deleteRequest(me, from);
      this.store.insertMatch(me, from, now);
      return { ok: {}, then: () => this.announceMatch(me, from) };
    });
  }

  private reject(_conn: Conn, _state: ConnState, me: string, msg: Msg): Outcome {
    const from = msg.from;
    if (!isValidId(from)) return { err: 'bad_id' };
    // The asker is not told.
    this.store.deleteRequest(from, me);
    return OK;
  }

  private remove(_conn: Conn, _state: ConnState, me: string, msg: Msg): Outcome {
    const user = msg.user;
    if (!isValidId(user)) return { err: 'bad_id' };
    const removed = user !== me && this.store.deleteMatch(me, user);
    if (!removed) return OK;
    return { ok: {}, then: () => this.announceUnmatch(me, user) };
  }

  private block(_conn: Conn, _state: ConnState, me: string, msg: Msg): Outcome {
    const user = msg.user;
    if (!isValidId(user)) return { err: 'bad_id' };
    if (user === me) return { err: 'self' };
    const now = this.clock.now();
    const r = this.store.transaction(() => {
      // Stored whether or not the id exists, so the `blocked` list does not reveal which ids exist.
      this.store.insertBlock(me, user, now);
      return {
        unmatched: this.store.deleteMatch(me, user),
        mine: this.store.deleteRequest(me, user),
        theirs: this.store.deleteRequest(user, me),
      };
    });
    return {
      ok: {},
      then: () => {
        if (r.unmatched) this.announceUnmatch(me, user);
        if (r.mine) {
          const c = this.conns.byUser(user);
          if (c) this.send(c, { t: 'request_gone', from: me });
        }
      },
    };
  }

  private unblock(_conn: Conn, _state: ConnState, me: string, msg: Msg): Outcome {
    const user = msg.user;
    if (!isValidId(user)) return { err: 'bad_id' };
    this.store.deleteBlock(me, user);
    return OK;
  }

  private deleteAccount(conn: Conn, state: ConnState, me: string, msg: Msg): Outcome {
    if (msg.confirm !== me) return { err: 'bad_request' };
    const { matches, outgoing } = this.store.transaction(() => {
      const matches = this.store.matchesOf(me).map((m) => m.userId);
      const outgoing = this.store.outgoingRequests(me);
      this.store.deleteUser(me);
      return { matches, outgoing };
    });
    this.onEvent('delete_account');
    return {
      ok: {},
      then: () => {
        // Retire the socket first so it no longer counts as online for anyone.
        conn.setState({ openedAt: state.openedAt, closed: true });
        for (const other of matches) {
          const c = this.conns.byUser(other);
          if (!c) continue;
          this.send(c, { t: 'unmatched', userId: me });
          this.send(c, { t: 'recipients', online: this.onlineMatchCount(other) });
        }
        for (const other of outgoing) {
          const c = this.conns.byUser(other);
          if (c) this.send(c, { t: 'request_gone', from: me });
        }
        conn.close(CLOSE.normal, 'account deleted');
      },
    };
  }

  // ------------------------------------------------------------------ live location (spec 5)

  private shareStart(conn: Conn, state: ConnState, me: string, msg: Msg): Outcome {
    const { sid, keys } = msg;
    if (!isB64urlOfLength(sid, 16) || !isPlainObject(keys)) return { err: 'bad_request' };
    const entries: Array<[string, string, string]> = [];
    for (const [to, v] of Object.entries(keys)) {
      if (!isPlainObject(v) || !isB64urlOfLength(v.key, 80) || !isB64urlOfLength(v.sig, 64)) {
        return { err: 'bad_request' };
      }
      entries.push([to, v.key, v.sig]);
    }
    const next: ConnState = { ...state, sharing: true, sid };
    // A rotation keeps the rate window; a fresh session starts without one.
    if (!state.sharing) delete next.lastLocAt;
    conn.setState(next);
    return {
      ok: {},
      then: () => {
        for (const [to, key, sig] of entries) {
          if (!isValidId(to) || to === me) continue;
          // Rule 1: matched at the moment the message arrives, and connected.
          if (this.store.matchSince(me, to) === undefined) continue;
          const c = this.conns.byUser(to);
          if (c) this.send(c, { t: 'share_key', from: me, sid, key, sig });
        }
        this.pushPresence(me, true, true);
      },
    };
  }

  private key(_conn: Conn, state: ConnState, me: string, msg: Msg): Outcome {
    const { to, sid, key, sig } = msg;
    if (!isValidId(to) || !isB64urlOfLength(sid, 16) || !isB64urlOfLength(key, 80) || !isB64urlOfLength(sig, 64)) {
      return { err: 'bad_request' };
    }
    return {
      ok: {},
      then: () => {
        if (!state.sharing || state.sid !== sid || to === me) return;
        if (this.store.matchSince(me, to) === undefined) return;
        const c = this.conns.byUser(to);
        if (c) this.send(c, { t: 'share_key', from: me, sid, key, sig });
      },
    };
  }

  private keyReq(_conn: Conn, _state: ConnState, me: string, msg: Msg): Outcome {
    const from = msg.from;
    if (!isValidId(from)) return { err: 'bad_request' };
    return {
      ok: {},
      then: () => {
        if (from === me || this.store.matchSince(me, from) === undefined) return;
        const c = this.conns.byUser(from);
        if (c) this.send(c, { t: 'key_req', from: me });
      },
    };
  }

  private shareStop(conn: Conn, state: ConnState, me: string): Outcome {
    const was = state.sharing === true;
    const next: ConnState = { ...state };
    delete next.sharing;
    delete next.sid;
    delete next.lastLocAt;
    conn.setState(next);
    if (!was) return OK;
    return { ok: {}, then: () => this.pushPresence(me, true, false) };
  }

  private loc(conn: Conn, state: ConnState, me: string, msg: Msg): void {
    const { sid, seq, box } = msg;
    if (!state.sharing || typeof sid !== 'string' || sid !== state.sid) {
      this.refuse(conn, state, 'not_sharing');
      return;
    }
    if (typeof box === 'string' && box.length > this.limits.boxChars) {
      this.refuse(conn, state, 'too_large');
      return;
    }
    if (!Number.isSafeInteger(seq) || (seq as number) < 1 || !isB64url(box)) {
      this.refuse(conn, state, 'bad_request');
      return;
    }
    const now = this.clock.now();
    const minGap = this.limits.minLocIntervalMs - this.limits.locToleranceMs;
    if (state.lastLocAt !== undefined && now - state.lastLocAt < minGap) {
      this.refuse(conn, state, 'rate');
      return;
    }
    conn.setState({ ...state, lastLocAt: now });
    // Built from the socket's own id and the validated fields only; nothing else from the body.
    const out = JSON.stringify({ v: PROTOCOL_VERSION, t: 'loc', from: me, sid, seq, box, at: now });
    // Rule 1: the recipient set is read from the store for this message.
    for (const m of this.store.matchesOf(me)) {
      const c = this.conns.byUser(m.userId);
      if (c) this.sendRaw(c, out);
    }
    this.onEvent('loc');
  }

  // ------------------------------------------------------------------ helpers

  private matchView(other: string, since: number) {
    const u = this.store.getUser(other);
    if (!u) return undefined;
    const c = this.conns.byUser(other);
    const st = c?.getState();
    return {
      userId: other,
      signPub: u.signPub,
      encPub: u.encPub,
      since,
      online: c !== undefined,
      sharing: st?.sharing === true,
    };
  }

  private onlineMatchCount(userId: string): number {
    let n = 0;
    for (const m of this.store.matchesOf(userId)) if (this.conns.byUser(m.userId)) n++;
    return n;
  }

  private announceMatch(a: string, b: string): void {
    const since = this.store.matchSince(a, b);
    if (since === undefined) return;
    for (const [x, y] of [
      [a, b],
      [b, a],
    ] as const) {
      const c = this.conns.byUser(x);
      if (!c) continue;
      const view = this.matchView(y, since);
      if (view) this.send(c, { t: 'matched', user: view });
      if (this.conns.byUser(y)) this.send(c, { t: 'recipients', online: this.onlineMatchCount(x) });
    }
  }

  /** `actor` removed or blocked `other`: confirmation to the actor, notice to the other side. */
  private announceUnmatch(actor: string, other: string): void {
    const ca = this.conns.byUser(actor);
    const co = this.conns.byUser(other);
    if (ca) {
      this.send(ca, { t: 'unmatched', userId: other });
      if (co) this.send(ca, { t: 'recipients', online: this.onlineMatchCount(actor) });
    }
    if (co) {
      this.send(co, { t: 'unmatched', userId: actor });
      if (ca) this.send(co, { t: 'recipients', online: this.onlineMatchCount(other) });
    }
  }

  private pushPresence(userId: string, online: boolean, sharing: boolean): void {
    for (const m of this.store.matchesOf(userId)) {
      const c = this.conns.byUser(m.userId);
      if (c) this.send(c, { t: 'presence', userId, online, sharing });
    }
  }

  /** Fixed-window counter in `rate`. Returns false (and counts nothing) when the window is full. */
  private takeRate(bucket: string, max: number, windowMs: number, now: number): boolean {
    const row = this.store.getRate(bucket);
    if (!row || now - row.windowStart >= windowMs || now < row.windowStart) {
      this.store.setRate(bucket, { count: 1, windowStart: now });
      return true;
    }
    if (row.count >= max) return false;
    this.store.setRate(bucket, { count: row.count + 1, windowStart: row.windowStart });
    return true;
  }

  /** Answers a refused message and counts a strike; too many strikes close the socket with 4008. */
  private refuse(conn: Conn, state: ConnState, code: string, re?: number): void {
    this.onEvent(`err:${code}`);
    this.send(conn, re === undefined ? { t: 'err', code } : { t: 'err', re, code });
    const now = this.clock.now();
    const fresh = state.strikeAt === undefined || now - state.strikeAt > this.limits.strikeWindowMs;
    const strikes = (fresh ? 0 : (state.strikes ?? 0)) + 1;
    const strikeAt = fresh ? now : state.strikeAt!;
    if (strikes > this.limits.maxStrikes) {
      this.onEvent('err:policy');
      this.closeConn(conn, CLOSE.policy, 'policy');
      return;
    }
    conn.setState({ ...state, strikes, strikeAt });
  }

  /** Closes a socket from the server side. */
  private closeConn(conn: Conn, code: number, reason: string): void {
    const st = conn.getState();
    if (st && !st.closed) this.retire(conn, st, true);
    conn.close(code, reason);
  }

  /**
   * Wipes the socket state (only `closed` remains) and, if the socket was the account's live one,
   * tells its connected matches that it went offline.
   */
  private retire(conn: Conn, st: ConnState, announce: boolean): void {
    conn.setState({ openedAt: st.openedAt, closed: true });
    const userId = st.userId;
    if (!announce || !userId) return;
    for (const m of this.store.matchesOf(userId)) {
      const c = this.conns.byUser(m.userId);
      if (!c) continue;
      this.send(c, { t: 'presence', userId, online: false, sharing: false });
      this.send(c, { t: 'recipients', online: this.onlineMatchCount(m.userId) });
    }
  }

  private send(conn: Conn, body: Record<string, unknown>): void {
    this.sendRaw(conn, JSON.stringify({ v: PROTOCOL_VERSION, ...body }));
  }

  private sendRaw(conn: Conn, text: string): void {
    try {
      conn.send(text);
    } catch {
      // A socket that is going away; its close event cleans up.
      this.onEvent('error:send');
    }
  }
}
