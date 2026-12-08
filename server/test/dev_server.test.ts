// Smoke test of the Node dev host: starts `src/node/dev_server.ts` as its own process on a free port
// (PORT=0), reads the ready line, and talks to it over real sockets. Waits are event-driven only.

import { spawn, type ChildProcess } from 'node:child_process';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import WebSocket from 'ws';
import { isValidId } from '../src/core/ids';
import { box, makeKeys, sid, sign, type Json, type Keys } from './helpers';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
let child: ChildProcess;
let url = '';
let stdout = '';

beforeAll(async () => {
  child = spawn(process.execPath, ['--import', 'tsx', join('src', 'node', 'dev_server.ts')], {
    cwd: root,
    env: { ...process.env, PORT: '0' },
    stdio: ['ignore', 'pipe', 'pipe'],
  });
  url = await new Promise<string>((resolve, reject) => {
    child.stdout!.setEncoding('utf8');
    child.stdout!.on('data', (chunk: string) => {
      stdout += chunk;
      const m = /relay listening on (ws:\/\/127\.0\.0\.1:\d+\/v1\/ws)/.exec(stdout);
      if (m) resolve(m[1]!);
    });
    child.stderr!.on('data', (d: Buffer) => process.stderr.write(d));
    child.once('exit', (code) => reject(new Error(`dev server exited with ${code}`)));
    child.once('error', reject);
  });
}, 30_000);

afterAll(() => {
  child?.kill();
});

class Peer {
  readonly ws: WebSocket;
  private readonly queue: Json[] = [];
  private readonly raw: string[] = [];
  private waiter: (() => void) | undefined;
  userId = '';
  keys!: Keys;
  private id = 1;

  constructor(target: string) {
    this.ws = new WebSocket(target);
    this.ws.on('message', (data) => {
      const text = String(data);
      this.raw.push(text);
      if (text !== 'pong') this.queue.push(JSON.parse(text) as Json);
      this.waiter?.();
    });
  }

  /** Resolves with the next message matching `pred` (event-driven, no timers). */
  async next(pred: (m: Json) => boolean = () => true): Promise<Json> {
    for (;;) {
      const i = this.queue.findIndex(pred);
      if (i >= 0) return this.queue.splice(i, 1)[0]!;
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

  /** Messages received and not yet consumed by next(). */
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

  close(): Promise<void> {
    return new Promise((r) => {
      this.ws.once('close', () => r());
      this.ws.close();
    });
  }
}

describe('dev host (src/node/dev_server.ts)', () => {
  it('prints the ready line', () => {
    expect(stdout).toMatch(/^relay listening on ws:\/\/127\.0\.0\.1:\d+\/v1\/ws\r?\n/);
  });

  it('serves /healthz and 404 elsewhere', async () => {
    const http = url.replace('ws://', 'http://').replace('/v1/ws', '');
    const h = await fetch(`${http}/healthz`);
    expect(h.status).toBe(200);
    expect(await h.text()).toBe('ok');
    expect((await fetch(`${http}/nope`)).status).toBe(404);
  });

  it('registers over a real socket and answers ping with pong', async () => {
    const p = new Peer(url);
    await p.register();
    expect(isValidId(p.userId)).toBe(true);
    p.ws.send('ping');
    await p.nextRaw('pong');
    await p.close();
  });

  it('end to end: match, share, loc arrives at the match only', async () => {
    const a = new Peer(url);
    const b = new Peer(url);
    const c = new Peer(url);
    await Promise.all([a.register(), b.register(), c.register()]);
    expect(await a.request('req', { to: b.userId })).toMatchObject({ t: 'ok' });
    await b.next((m) => m.t === 'request');
    expect(await b.request('accept', { from: a.userId })).toMatchObject({ t: 'ok' });
    await a.next((m) => m.t === 'matched');
    expect(await a.request('share_start', { sid: sid(1), keys: {} })).toMatchObject({ t: 'ok' });
    await b.next((m) => m.t === 'presence' && m.sharing === true);
    a.send({ t: 'loc', sid: sid(1), seq: 1, box: box() });
    const loc = await b.next((m) => m.t === 'loc');
    expect(loc).toMatchObject({ from: a.userId, sid: sid(1), seq: 1, box: box() });
    // C (not matched) got nothing but its own handshake messages; a round trip proves delivery order.
    expect(await c.request('unblock', { user: a.userId })).toMatchObject({ t: 'ok' });
    expect(c.pending().filter((m) => m.t === 'loc' || m.t === 'share_key')).toEqual([]);
    await Promise.all([a.close(), b.close(), c.close()]);
  });
});
