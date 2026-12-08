// Test world: in-memory store, fake clock, deterministic random bytes, fake sockets whose state is
// kept as a serialized string (like a hibernation attachment), and a registry that has no index of its
// own: byUser() scans the sockets' states, which is what the Durable Object does after a wake.

import { b64urlDecode, b64urlEncode } from '../src/core/b64url';
import { MemoryStore } from '../src/core/memory_store';
import { Relay } from '../src/core/relay';
import type { Clock, Conn, Conns, ConnState, Limits, RandomBytes } from '../src/core/types';

export class FakeClock implements Clock {
  constructor(public t = 1_796_700_000_000) {}
  now(): number {
    return this.t;
  }
  advance(ms: number): void {
    this.t += ms;
  }
}

/** Deterministic byte source (xorshift32). Tests never depend on real randomness. */
export function seededRandom(seed = 0x9e3779b9): RandomBytes {
  let x = seed >>> 0 || 1;
  return (n) => {
    const out = new Uint8Array(n);
    for (let i = 0; i < n; i++) {
      x ^= x << 13;
      x >>>= 0;
      x ^= x >>> 17;
      x ^= x << 5;
      x >>>= 0;
      out[i] = x & 0xff;
    }
    return out;
  };
}

export class FakeConn implements Conn {
  /** Serialized state, as an attachment would hold it. */
  attachment: string | null = null;
  readonly sent: string[] = [];
  closedWith: { code: number; reason: string } | undefined;
  /** The transport is open (neither side closed it). */
  open = true;

  send(text: string): void {
    if (!this.open) throw new Error('send on closed socket');
    this.sent.push(text);
  }
  close(code: number, reason: string): void {
    if (this.closedWith === undefined) this.closedWith = { code, reason };
    this.open = false;
  }
  getState(): ConnState | undefined {
    return this.attachment === null ? undefined : (JSON.parse(this.attachment) as ConnState);
  }
  setState(state: ConnState): void {
    this.attachment = JSON.stringify(state);
  }
}

export class FakeHost implements Conns {
  readonly all: FakeConn[] = [];
  byUser(userId: string): Conn | undefined {
    return this.all.find((c) => {
      if (!c.open) return false;
      const st = c.getState();
      return st?.userId === userId && !st.closed;
    });
  }
}

export interface Keys {
  privateKey: CryptoKey;
  signPub: string;
  encPub: string;
}

export async function makeKeys(): Promise<Keys> {
  const pair = (await crypto.subtle.generateKey({ name: 'Ed25519' }, true, ['sign', 'verify'])) as CryptoKeyPair;
  const raw = new Uint8Array((await crypto.subtle.exportKey('raw', pair.publicKey)) as ArrayBuffer);
  // The relay never uses encPub; any 32 bytes stand in for an X25519 public key here.
  const enc = crypto.getRandomValues(new Uint8Array(32));
  return { privateKey: pair.privateKey, signPub: b64urlEncode(raw), encPub: b64urlEncode(enc) };
}

export async function sign(keys: Keys, ...parts: string[]): Promise<string> {
  const sig = await crypto.subtle.sign({ name: 'Ed25519' }, keys.privateKey, new TextEncoder().encode(parts.join('\n')));
  return b64urlEncode(new Uint8Array(sig));
}

export type Json = Record<string, unknown>;

export class Client {
  userId = '';
  keys!: Keys;
  nextId = 1;
  private read = 0;

  constructor(
    readonly world: World,
    readonly conn: FakeConn,
  ) {}

  get nonce(): string {
    return (this.all()[0] as Json).nonce as string;
  }

  /** Every message received since the socket opened (pong excluded). */
  all(): Json[] {
    return this.conn.sent.filter((s) => s !== 'pong').map((s) => JSON.parse(s) as Json);
  }

  /** Messages received since the last call to take(). */
  take(): Json[] {
    const out = this.conn.sent.slice(this.read).filter((s) => s !== 'pong');
    this.read = this.conn.sent.length;
    return out.map((s) => JSON.parse(s) as Json);
  }

  /** Raw frames received since the last take()/takeRaw(). */
  takeRaw(): string[] {
    const out = this.conn.sent.slice(this.read);
    this.read = this.conn.sent.length;
    return out;
  }

  async raw(text: string): Promise<void> {
    await this.world.relay.onMessage(this.conn, text);
  }

  async send(body: Json): Promise<void> {
    await this.raw(JSON.stringify({ v: 1, ...body }));
  }

  /** Sends a request and returns its reply (and only its reply). */
  async request(t: string, fields: Json = {}): Promise<Json> {
    const id = this.nextId++;
    const before = this.conn.sent.length;
    await this.send({ t, id, ...fields });
    const replies = this.conn.sent
      .slice(before)
      .map((s) => JSON.parse(s) as Json)
      .filter((m) => m.re === id);
    if (replies.length !== 1) throw new Error(`expected exactly one reply to ${t}, got ${replies.length}`);
    return replies[0]!;
  }

  /** Same as request() but returns the raw reply frame, for byte-level comparisons. */
  async requestRaw(t: string, fields: Json = {}): Promise<{ raw: string; id: number }> {
    const id = this.nextId++;
    const before = this.conn.sent.length;
    await this.send({ t, id, ...fields });
    const replies = this.conn.sent.slice(before).filter((s) => (JSON.parse(s) as Json).re === id);
    if (replies.length !== 1) throw new Error(`expected exactly one reply to ${t}`);
    return { raw: replies[0]!, id };
  }

  /** The client goes away (network close). */
  disconnect(): void {
    this.conn.open = false;
    this.world.relay.onClose(this.conn);
  }

  state(): ConnState | undefined {
    return this.conn.getState();
  }
}

export interface WorldOptions {
  limits?: Partial<Limits>;
  random?: RandomBytes;
}

export class World {
  readonly store = new MemoryStore();
  readonly host = new FakeHost();
  readonly clock = new FakeClock();
  readonly random: RandomBytes;
  relay: Relay;

  constructor(readonly options: WorldOptions = {}) {
    this.random = options.random ?? seededRandom();
    this.relay = this.makeRelay();
  }

  makeRelay(host: Conns = this.host): Relay {
    return new Relay({
      store: this.store,
      conns: host,
      clock: this.clock,
      random: this.random,
      app: { min: '0.1.0', latest: '0.2.0', url: 'https://example.invalid/app' },
      limits: this.options.limits,
    });
  }

  /** Opens a socket and returns a client that has received `hello`. */
  open(addressHash = 'addr-1'): Client {
    const conn = new FakeConn();
    this.host.all.push(conn);
    this.relay.onOpen(conn, addressHash);
    return new Client(this, conn);
  }

  async register(addressHash = 'addr-1', keys?: Keys): Promise<Client> {
    const c = this.open(addressHash);
    c.keys = keys ?? (await makeKeys());
    const sig = await sign(c.keys, 'hammasir-v1-register', c.nonce, c.keys.signPub, c.keys.encPub);
    const reply = await c.request('register', { signPub: c.keys.signPub, encPub: c.keys.encPub, sig });
    if (reply.t !== 'ok') throw new Error(`register failed: ${JSON.stringify(reply)}`);
    c.userId = reply.userId as string;
    c.nextId = 1; // requests after the handshake are numbered from 1 in tests
    c.take();
    return c;
  }

  async auth(userId: string, keys: Keys): Promise<Client> {
    const c = this.open();
    c.keys = keys;
    const sig = await sign(keys, 'hammasir-v1-auth', c.nonce, userId);
    const reply = await c.request('auth', { userId, sig });
    if (reply.t !== 'ok') throw new Error(`auth failed: ${JSON.stringify(reply)}`);
    c.userId = userId;
    c.nextId = 1;
    return c;
  }

  /** Makes a match between two connected clients through req + accept, then clears their inboxes. */
  async match(a: Client, b: Client): Promise<void> {
    const r1 = await a.request('req', { to: b.userId });
    if (r1.t !== 'ok') throw new Error(`req failed: ${JSON.stringify(r1)}`);
    const r2 = await b.request('accept', { from: a.userId });
    if (r2.t !== 'ok') throw new Error(`accept failed: ${JSON.stringify(r2)}`);
    a.take();
    b.take();
  }
}

// ---- wire values

export function sid(n: number): string {
  return b64urlEncode(new Uint8Array(16).fill(n));
}

export function sealedKey(n: number): string {
  return b64urlEncode(new Uint8Array(80).fill(n));
}

export function sig64(n: number): string {
  return b64urlEncode(new Uint8Array(64).fill(n));
}

export function box(len = 100, n = 7): string {
  // `len` characters of canonical base64url.
  const bytes = Math.floor((len * 3) / 4);
  const s = b64urlEncode(new Uint8Array(bytes).fill(n));
  if (s.length !== len || !b64urlDecode(s)) throw new Error(`cannot make a box of ${len} characters`);
  return s;
}

export function ofType(msgs: Json[], t: string): Json[] {
  return msgs.filter((m) => m.t === t);
}
