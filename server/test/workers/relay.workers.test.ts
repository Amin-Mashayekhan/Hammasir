// Integration test of the Cloudflare glue (worker.ts + relay_object.ts + sql_store.ts) in workerd.
// Waits are event-driven only.

import { evictDurableObject, runInDurableObject } from 'cloudflare:test';
import { env, exports } from 'cloudflare:workers';
import { describe, expect, it } from 'vitest';
import type { RelayObject } from '../../src/cloudflare/relay_object';
import { box, makeKeys, sid, sign, type Json, type Keys } from '../helpers';

const ORIGIN = 'https://relay.example.test';
const CLIENT_IP = '203.0.113.77';

class Peer {
  private readonly queue: Json[] = [];
  private readonly raw: string[] = [];
  private waiter: (() => void) | undefined;
  closed: { code: number } | undefined;
  userId = '';
  keys!: Keys;
  private id = 1;

  constructor(readonly ws: WebSocket) {
    ws.accept();
    ws.addEventListener('message', (e) => {
      const text = String(e.data);
      this.raw.push(text);
      if (text !== 'pong') this.queue.push(JSON.parse(text) as Json);
      this.waiter?.();
    });
    ws.addEventListener('close', (e) => {
      this.closed = { code: e.code };
      this.waiter?.();
    });
  }

  static async open(ip = CLIENT_IP): Promise<Peer> {
    const res = await exports.default.fetch(`${ORIGIN}/v1/ws`, {
      headers: { Upgrade: 'websocket', 'CF-Connecting-IP': ip },
    });
    expect(res.status).toBe(101);
    return new Peer(res.webSocket!);
  }

  async next(pred: (m: Json) => boolean = () => true): Promise<Json> {
    for (;;) {
      const i = this.queue.findIndex(pred);
      if (i >= 0) return this.queue.splice(i, 1)[0]!;
      if (this.closed) throw new Error(`socket closed (${this.closed.code}) while waiting`);
      await new Promise<void>((r) => (this.waiter = r));
    }
  }

  async nextRaw(value: string): Promise<void> {
    for (;;) {
      const i = this.raw.indexOf(value);
      if (i >= 0) {
        this.raw.splice(i, 1);
        return;
      }
      await new Promise<void>((r) => (this.waiter = r));
    }
  }

  pending(): Json[] {
    return [...this.queue];
  }

  send(body: Json): void {
    this.ws.send(JSON.stringify({ v: 1, ...body }));
  }

  async request(t: string, fields: Json = {}): Promise<Json> {
    const id = this.id++;
    this.send({ t, id, ...fields });
    return this.next((m) => m.re === id);
  }

  async register(): Promise<void> {
    const hello = await this.next((m) => m.t === 'hello');
    this.keys = await makeKeys();
    const sig = await sign(this.keys, 'hammasir-v1-register', hello.nonce as string, this.keys.signPub, this.keys.encPub);
    const ok = await this.request('register', { signPub: this.keys.signPub, encPub: this.keys.encPub, sig });
    expect(ok).toMatchObject({ t: 'ok' });
    this.userId = ok.userId as string;
    await this.next((m) => m.t === 'state');
  }
}

function stub() {
  return env.RELAY.get(env.RELAY.idFromName('relay'));
}

describe('worker routes', () => {
  it('GET /healthz is 200 ok; other paths 404; /v1/ws without upgrade 426', async () => {
    const h = await exports.default.fetch(`${ORIGIN}/healthz`);
    expect(h.status).toBe(200);
    expect(await h.text()).toBe('ok');
    expect((await exports.default.fetch(`${ORIGIN}/`)).status).toBe(404);
    expect((await exports.default.fetch(`${ORIGIN}/v1/other`)).status).toBe(404);
    expect((await exports.default.fetch(`${ORIGIN}/v1/ws`, { method: 'POST' })).status).toBe(404);
    expect((await exports.default.fetch(`${ORIGIN}/v1/ws`)).status).toBe(426);
  });
});

describe('relay durable object', () => {
  it('register, match, share, loc arrives; SQLite holds no location data; survives hibernation', async () => {
    const a = await Peer.open();
    const b = await Peer.open();
    const c = await Peer.open();
    await a.register();
    await b.register();
    await c.register();

    // ping/pong text frames (runtime auto-response)
    a.ws.send('ping');
    await a.nextRaw('pong');

    expect(await a.request('req', { to: b.userId })).toMatchObject({ t: 'ok' });
    await b.next((m) => m.t === 'request' && m.from === a.userId);
    expect(await b.request('accept', { from: a.userId })).toMatchObject({ t: 'ok' });
    await a.next((m) => m.t === 'matched');

    const theSid = sid(33);
    const theBox = box(600, 99);
    expect(await a.request('share_start', { sid: theSid, keys: {} })).toMatchObject({ t: 'ok' });
    await b.next((m) => m.t === 'presence' && m.sharing === true);
    a.send({ t: 'loc', sid: theSid, seq: 1, box: theBox });
    const loc = await b.next((m) => m.t === 'loc');
    expect(loc).toMatchObject({ from: a.userId, sid: theSid, seq: 1, box: theBox, at: expect.any(Number) });

    // Look inside the object's SQLite.
    await runInDurableObject(stub(), (_instance: RelayObject, state) => {
      const sql = state.storage.sql;
      const tables = sql
        .exec<{ name: string }>(`SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE '\\_%' ESCAPE '\\' AND name NOT LIKE 'sqlite%' ORDER BY name`)
        .toArray()
        .map((r) => r.name);
      expect(tables).toEqual(['blocks', 'match_requests', 'matches', 'meta', 'rate', 'users']);
      let everything = '';
      for (const t of tables) everything += JSON.stringify(sql.exec(`SELECT * FROM ${t}`).toArray());
      expect(everything).not.toContain(theSid);
      expect(everything).not.toContain(theBox.slice(0, 32));
      expect(everything).not.toContain(CLIENT_IP);
      expect(everything).toContain(a.userId);
      const meta = Object.fromEntries(
        sql.exec<{ key: string; value: string }>(`SELECT key, value FROM meta`).toArray().map((r) => [r.key, r.value]),
      );
      expect(meta.schema_version).toBe('2');
      expect(meta.address_salt).toMatch(/^[A-Za-z0-9_-]{43}$/);
      const buckets = sql.exec<{ bucket: string }>(`SELECT bucket FROM rate`).toArray().map((r) => r.bucket);
      expect(buckets.some((x) => x.startsWith('reg:'))).toBe(true);
      expect(sql.exec(`SELECT COUNT(*) AS n FROM matches`).one().n).toBe(1);
    });

    // Hibernate the object: memory is wiped, sockets and their attachments survive.
    await evictDurableObject(stub());
    await runInDurableObject(stub(), (instance: RelayObject) => {
      // A fresh instance: the userId -> socket index has not been rebuilt yet.
      expect((instance as unknown as { index: unknown }).index).toBeNull();
    });
    a.send({ t: 'loc', sid: theSid, seq: 2, box: theBox });
    // The rate limit survived in the attachment: this one is refused.
    expect(await a.next((m) => m.t === 'err')).toEqual({ v: 1, t: 'err', code: 'rate' });

    // After a wake, a remove still takes effect for the very next message.
    expect(await a.request('remove', { user: b.userId })).toMatchObject({ t: 'ok' });
    await b.next((m) => m.t === 'unmatched');
    expect(await a.request('share_start', { sid: sid(34), keys: { [b.userId]: { key: 'A'.repeat(107), sig: 'A'.repeat(86) } } })).toMatchObject({ t: 'ok' });
    // C is not matched with anyone: a round trip through C proves the object answered in order.
    expect(await c.request('unblock', { user: a.userId })).toMatchObject({ t: 'ok' });
    expect(await b.request('unblock', { user: a.userId })).toMatchObject({ t: 'ok' });
    expect(b.pending().filter((m) => m.t === 'loc' || m.t === 'share_key')).toEqual([]);
    expect(c.pending().filter((m) => m.t === 'loc' || m.t === 'share_key')).toEqual([]);

    // A second socket for A replaces the first with 4003.
    const a2 = await Peer.open();
    const hello = await a2.next((m) => m.t === 'hello');
    const asig = await sign(a.keys, 'hammasir-v1-auth', hello.nonce as string, a.userId);
    expect(await a2.request('auth', { userId: a.userId, sig: asig })).toMatchObject({ t: 'ok', userId: a.userId });
    await a.next((m) => m.t === '__never__').catch(() => undefined);
    expect(a.closed?.code).toBe(4003);

    for (const p of [a2, b, c]) p.ws.close(1000, 'bye');
  });
});
