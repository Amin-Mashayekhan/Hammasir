// Host-agnostic interfaces. Nothing here may depend on Cloudflare or Node types.

export interface Clock {
  /** Milliseconds since the Unix epoch, UTC. */
  now(): number;
}

/** Returns n cryptographically random bytes. */
export type RandomBytes = (n: number) => Uint8Array;

export interface Limits {
  /** Maximum frame size in UTF-8 bytes (spec 1). */
  maxFrameBytes: number;
  /** Maximum `loc.box` length in characters (spec 5). */
  boxChars: number;
  /** Minimum time between accepted `loc` messages (spec 5). */
  minLocIntervalMs: number;
  /** Tolerance for network bunching on the interval above (spec 5). */
  locToleranceMs: number;
  /** Matches per account (spec 4). */
  maxMatches: number;
  /** `req` per account per window (spec 4). */
  reqPerWindow: number;
  reqWindowMs: number;
  /** New accounts per address per window (spec 4). */
  registersPerWindow: number;
  registerWindowMs: number;
  /** Handshake must finish within this time of the socket opening (spec 3). */
  handshakeMs: number;
  /** Close with 4008 after this many refused messages within `strikeWindowMs` (spec 1, close codes). */
  maxStrikes: number;
  strikeWindowMs: number;
}

export const DEFAULT_LIMITS: Readonly<Limits> = Object.freeze({
  maxFrameBytes: 8192,
  boxChars: 1024,
  minLocIntervalMs: 3000,
  locToleranceMs: 500,
  maxMatches: 20,
  reqPerWindow: 10,
  reqWindowMs: 60 * 60 * 1000,
  registersPerWindow: 5,
  registerWindowMs: 24 * 60 * 60 * 1000,
  handshakeMs: 30_000,
  maxStrikes: 20,
  strikeWindowMs: 60_000,
});

export interface AppInfo {
  min: string;
  latest: string;
  url: string;
}

/**
 * Per-socket state. Small and JSON-serialisable because with hibernation it lives in the socket
 * attachment, not in memory. Spec 5 rule 2 lists what may be kept; `addr` (salted address hash) lives
 * here only until the handshake ends, and `strikes`/`strikeAt` count refused messages for close 4008.
 */
export interface ConnState {
  /** Authenticated user id; absent before the handshake finishes. */
  userId?: string;
  /** Handshake nonce (base64url); removed once the handshake finishes. */
  nonce?: string;
  /** Server time the socket opened. */
  openedAt: number;
  /** A handshake is being verified (signature check is async). */
  pending?: boolean;
  /** Salted hash of the network address, only until the handshake finishes. */
  addr?: string;
  sharing?: boolean;
  sid?: string;
  /** Server time of the last accepted `loc` of the current sharing session. */
  lastLocAt?: number;
  strikes?: number;
  strikeAt?: number;
  /** The relay has closed (or is closing) this socket; further messages are ignored. */
  closed?: boolean;
}

export interface Conn {
  send(text: string): void;
  close(code: number, reason: string): void;
  getState(): ConnState | undefined;
  /** Persists the state (with hibernation: the socket attachment) and keeps the user index in step. */
  setState(state: ConnState): void;
}

export interface Conns {
  /** The live authenticated socket of an account, if any. */
  byUser(userId: string): Conn | undefined;
}

// ---- Store (spec 6). Synchronous on purpose: Durable Object SQLite is synchronous. ----

export interface UserRow {
  id: string;
  signPub: string;
  encPub: string;
  createdAt: number;
  lastSeenAt: number;
}

export interface MatchRow {
  userId: string;
  since: number;
}

export interface RequestRow {
  from: string;
  at: number;
}

export interface RateRow {
  count: number;
  windowStart: number;
}

export interface Store {
  getUser(id: string): UserRow | undefined;
  /** The account registered with this signing key, if any. */
  getUserBySignPub(signPub: string): UserRow | undefined;
  insertUser(row: UserRow): void;
  touchUser(id: string, lastSeenAt: number): void;
  /** Deletes the user and every row that names it (requests, matches, blocks both ways, its req bucket). */
  deleteUser(id: string): void;

  hasRequest(from: string, to: string): boolean;
  insertRequest(from: string, to: string, at: number): void;
  /** Returns true if a row was deleted. */
  deleteRequest(from: string, to: string): boolean;
  incomingRequests(to: string): RequestRow[];
  outgoingRequests(from: string): string[];

  /** Order of a and b does not matter. */
  matchSince(a: string, b: string): number | undefined;
  insertMatch(a: string, b: string, at: number): void;
  deleteMatch(a: string, b: string): boolean;
  matchesOf(userId: string): MatchRow[];
  countMatches(userId: string): number;

  isBlocked(owner: string, blocked: string): boolean;
  insertBlock(owner: string, blocked: string, at: number): void;
  deleteBlock(owner: string, blocked: string): boolean;
  blockedBy(owner: string): string[];

  getRate(bucket: string): RateRow | undefined;
  setRate(bucket: string, row: RateRow): void;
  deleteRate(bucket: string): void;
  /** Deletes rate rows whose window started before `before`. */
  pruneRate(before: number): void;

  getMeta(key: string): string | undefined;
  setMeta(key: string, value: string): void;

  /** Runs fn atomically (all or nothing). */
  transaction<T>(fn: () => T): T;
}
