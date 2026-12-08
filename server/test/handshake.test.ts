import { describe, expect, it } from 'vitest';
import { b64urlDecode } from '../src/core/b64url';
import { isValidId } from '../src/core/ids';
import { makeKeys, sign, World, type Json } from './helpers';

describe('hello', () => {
  it('is sent on open with a 32-byte nonce, server time, versions and app info', () => {
    const w = new World();
    const c = w.open();
    const [hello] = c.all();
    expect(hello).toEqual({
      v: 1,
      t: 'hello',
      nonce: expect.any(String),
      now: w.clock.now(),
      proto: { min: 1, max: 1 },
      app: { min: '0.1.0', latest: '0.2.0', url: 'https://example.invalid/app' },
    });
    expect(b64urlDecode(hello!.nonce as string)?.length).toBe(32);
    expect(c.state()).toMatchObject({ nonce: hello!.nonce, openedAt: w.clock.now(), addr: 'addr-1' });
  });

  it('gives every socket a different nonce', () => {
    const w = new World();
    expect(w.open().nonce).not.toBe(w.open().nonce);
  });
});

describe('register', () => {
  it('creates an account, answers ok with the id, then sends the state snapshot', async () => {
    const w = new World();
    const c = w.open();
    const keys = await makeKeys();
    const sig = await sign(keys, 'hammasir-v1-register', c.nonce, keys.signPub, keys.encPub);
    await c.send({ t: 'register', id: 1, signPub: keys.signPub, encPub: keys.encPub, sig });
    const [, ok, state] = c.all();
    expect(ok).toEqual({ v: 1, t: 'ok', re: 1, userId: expect.any(String) });
    expect(isValidId(ok!.userId)).toBe(true);
    expect(state).toEqual({
      v: 1,
      t: 'state',
      now: w.clock.now(),
      userId: ok!.userId,
      matches: [],
      incoming: [],
      blocked: [],
      recipients: 0,
    });
    const user = w.store.getUser(ok!.userId as string);
    expect(user).toMatchObject({ signPub: keys.signPub, encPub: keys.encPub, createdAt: w.clock.now() });
    // Nonce and address hash are dropped once the handshake is done.
    expect(c.state()).toEqual({ openedAt: w.clock.now(), userId: ok!.userId });
    expect(c.conn.closedWith).toBeUndefined();
  });

  it('gives the same account back when the same keys register again', async () => {
    const w = new World();
    const keys = await makeKeys();
    const ids: unknown[] = [];
    // More often than the daily limit of new accounts per address: a repeat is not a new account.
    for (let i = 0; i < 8; i++) {
      const c = w.open();
      const sig = await sign(keys, 'hammasir-v1-register', c.nonce, keys.signPub, keys.encPub);
      await c.send({ t: 'register', id: 1, signPub: keys.signPub, encPub: keys.encPub, sig });
      const [, ok, state] = c.all();
      expect(ok).toMatchObject({ t: 'ok', re: 1 });
      expect(state).toMatchObject({ t: 'state', userId: ok!.userId });
      ids.push(ok!.userId);
    }
    expect(new Set(ids).size).toBe(1);
    expect(JSON.parse(w.store.dump()).users).toHaveLength(1);
  });

  it('refuses the same signing key with another encryption key', async () => {
    const w = new World();
    const keys = await makeKeys();
    const other = await makeKeys();
    const first = w.open();
    await first.send({
      t: 'register',
      id: 1,
      signPub: keys.signPub,
      encPub: keys.encPub,
      sig: await sign(keys, 'hammasir-v1-register', first.nonce, keys.signPub, keys.encPub),
    });
    const c = w.open();
    await c.send({
      t: 'register',
      id: 1,
      signPub: keys.signPub,
      encPub: other.encPub,
      sig: await sign(keys, 'hammasir-v1-register', c.nonce, keys.signPub, other.encPub),
    });
    expect(c.all()[1]).toEqual({ v: 1, t: 'err', re: 1, code: 'bad_request' });
    expect(c.conn.closedWith?.code).toBe(4002);
    expect(JSON.parse(w.store.dump()).users).toHaveLength(1);
  });

  it('refuses a bad signature with bad_signature and close 4002, storing nothing', async () => {
    const w = new World();
    const c = w.open();
    const keys = await makeKeys();
    const other = await makeKeys();
    const sig = await sign(other, 'hammasir-v1-register', c.nonce, keys.signPub, keys.encPub);
    await c.send({ t: 'register', id: 1, signPub: keys.signPub, encPub: keys.encPub, sig });
    expect(c.all()[1]).toEqual({ v: 1, t: 'err', re: 1, code: 'bad_signature' });
    expect(c.conn.closedWith?.code).toBe(4002);
    expect(JSON.parse(w.store.dump()).users).toEqual([]);
  });

  it('refuses a signature over another nonce', async () => {
    const w = new World();
    const first = w.open();
    const c = w.open();
    const keys = await makeKeys();
    const sig = await sign(keys, 'hammasir-v1-register', first.nonce, keys.signPub, keys.encPub);
    await c.send({ t: 'register', id: 1, signPub: keys.signPub, encPub: keys.encPub, sig });
    expect(c.all()[1]).toMatchObject({ t: 'err', code: 'bad_signature' });
  });

  it('refuses malformed keys with bad_request and close 4002', async () => {
    const w = new World();
    const c = w.open();
    await c.send({ t: 'register', id: 1, signPub: 'abc', encPub: 'def', sig: 'x' });
    expect(c.all()[1]).toEqual({ v: 1, t: 'err', re: 1, code: 'bad_request' });
    expect(c.conn.closedWith?.code).toBe(4002);
  });

  it('allows 5 new accounts per address per day, then register_limit with close 4008', async () => {
    const w = new World();
    for (let i = 0; i < 5; i++) await w.register('addr-x');
    const c = w.open('addr-x');
    const keys = await makeKeys();
    const sig = await sign(keys, 'hammasir-v1-register', c.nonce, keys.signPub, keys.encPub);
    await c.send({ t: 'register', id: 1, signPub: keys.signPub, encPub: keys.encPub, sig });
    expect(c.all()[1]).toEqual({ v: 1, t: 'err', re: 1, code: 'register_limit' });
    expect(c.conn.closedWith?.code).toBe(4008);
    // Another address is not affected.
    await expect(w.register('addr-y')).resolves.toBeDefined();
    // A day later the same address may register again.
    w.clock.advance(24 * 60 * 60 * 1000);
    await expect(w.register('addr-x')).resolves.toBeDefined();
  });

  it('keeps the address only as the hash given by the host, in rate.bucket', async () => {
    const w = new World();
    await w.register('salted-hash-123');
    const dump = w.store.dump();
    expect(dump).toContain('reg:salted-hash-123');
  });
});

describe('auth', () => {
  it('logs in an existing account and sends the snapshot', async () => {
    const w = new World();
    const a = await w.register();
    a.disconnect();
    const c = w.open();
    const sig = await sign(a.keys, 'hammasir-v1-auth', c.nonce, a.userId);
    await c.send({ t: 'auth', id: 9, userId: a.userId, sig });
    const [, ok, state] = c.all();
    expect(ok).toEqual({ v: 1, t: 'ok', re: 9, userId: a.userId });
    expect(state).toMatchObject({ t: 'state', userId: a.userId, matches: [], recipients: 0 });
    expect(c.state()).toEqual({ openedAt: w.clock.now(), userId: a.userId });
  });

  it('answers a bad signature and an unknown id with the same bytes (unknown_user, close 4002)', async () => {
    const w = new World();
    const a = await w.register();
    const stranger = await makeKeys();

    const c1 = w.open();
    const badSig = await sign(stranger, 'hammasir-v1-auth', c1.nonce, a.userId);
    await c1.send({ t: 'auth', id: 1, userId: a.userId, sig: badSig });

    const c2 = w.open();
    const unknownId = 'ABCDEFGHB'; // valid check character, no such account
    expect(w.store.getUser(unknownId)).toBeUndefined();
    const sig2 = await sign(stranger, 'hammasir-v1-auth', c2.nonce, unknownId);
    await c2.send({ t: 'auth', id: 1, userId: unknownId, sig: sig2 });

    expect(c1.conn.sent[1]).toBe('{"v":1,"t":"err","re":1,"code":"unknown_user"}');
    expect(c2.conn.sent[1]).toBe(c1.conn.sent[1]);
    expect(c1.conn.closedWith?.code).toBe(4002);
    expect(c2.conn.closedWith?.code).toBe(4002);
  });

  it('refuses an id with a wrong check character as bad_request', async () => {
    const w = new World();
    const c = w.open();
    await c.send({ t: 'auth', id: 1, userId: 'ABCDEFGHC', sig: 'A'.repeat(86) });
    expect(c.all()[1]).toEqual({ v: 1, t: 'err', re: 1, code: 'bad_request' });
    expect(c.conn.closedWith?.code).toBe(4002);
  });

  it('a newer socket of the same account closes the older one with 4003', async () => {
    const w = new World();
    const a1 = await w.register();
    const b = await w.register();
    await w.match(a1, b);
    const a2 = await w.auth(a1.userId, a1.keys);

    expect(a1.conn.closedWith).toEqual({ code: 4003, reason: 'replaced' });
    expect(a1.state()).toEqual({ openedAt: expect.any(Number), closed: true });
    expect(w.host.byUser(a1.userId)).toBe(a2.conn);
    // B sees A come back as a fresh presence; the number of its connected matches did not change.
    expect(b.take()).toEqual([{ v: 1, t: 'presence', userId: a1.userId, online: true, sharing: false }]);

    // A late close event of the old socket changes nothing for B.
    w.relay.onClose(a1.conn);
    expect(b.take()).toEqual([]);
    expect(w.host.byUser(a1.userId)).toBe(a2.conn);
  });

  it('only register and auth are accepted before the handshake', async () => {
    const w = new World();
    const c = w.open();
    await c.send({ t: 'req', id: 1, to: 'ABCDEFGHB' });
    expect(c.all()[1]).toEqual({ v: 1, t: 'err', re: 1, code: 'bad_request' });
    expect(c.conn.closedWith).toBeUndefined();
  });

  it('register or auth after the handshake is refused', async () => {
    const w = new World();
    const a = await w.register();
    const r = await a.request('auth', { userId: a.userId, sig: 'A'.repeat(86) });
    expect(r).toEqual({ v: 1, t: 'err', re: 1, code: 'bad_request' });
    expect(a.conn.closedWith).toBeUndefined();
  });
});

describe('handshake timeout', () => {
  it('closes with 4009 when the first message comes more than 30 s after open', async () => {
    const w = new World();
    const c = w.open();
    const keys = await makeKeys();
    const sig = await sign(keys, 'hammasir-v1-register', c.nonce, keys.signPub, keys.encPub);
    w.clock.advance(30_001);
    await c.send({ t: 'register', id: 1, signPub: keys.signPub, encPub: keys.encPub, sig });
    expect(c.conn.closedWith?.code).toBe(4009);
    expect(c.all().length).toBe(1); // hello only, no reply
    expect(JSON.parse(w.store.dump()).users).toEqual([]);
  });

  it('accepts a handshake exactly at 30 s', async () => {
    const w = new World();
    const c = w.open();
    const keys = await makeKeys();
    const sig = await sign(keys, 'hammasir-v1-register', c.nonce, keys.signPub, keys.encPub);
    w.clock.advance(30_000);
    await c.send({ t: 'register', id: 1, signPub: keys.signPub, encPub: keys.encPub, sig });
    expect(c.all()[1]).toMatchObject({ t: 'ok', re: 1 });
  });
});

describe('versions', () => {
  it('answers an unsupported version with err/version and closes 4001', async () => {
    const w = new World();
    const c = w.open();
    await c.raw('{"v":2,"t":"auth","id":1}');
    expect(c.conn.sent[1]).toBe('{"v":1,"t":"err","code":"version","min":1,"max":1}');
    expect(c.conn.closedWith?.code).toBe(4001);
  });

  it('also after the handshake, and the matches see the socket go offline', async () => {
    const w = new World();
    const a = await w.register();
    const b = await w.register();
    await w.match(a, b);
    await a.raw('{"v":0,"t":"req","id":5,"to":"x"}');
    expect(a.take()).toEqual([{ v: 1, t: 'err', code: 'version', min: 1, max: 1 }]);
    expect(a.conn.closedWith?.code).toBe(4001);
    expect(b.take()).toEqual([
      { v: 1, t: 'presence', userId: a.userId, online: false, sharing: false },
      { v: 1, t: 'recipients', online: 0 },
    ]);
  });
});

describe('framing', () => {
  it('answers the text frame ping with pong', async () => {
    const w = new World();
    const c = w.open();
    await c.raw('ping');
    expect(c.conn.sent.at(-1)).toBe('pong');
  });

  it('refuses a frame over 8192 bytes with too_large', async () => {
    const w = new World();
    const a = await w.register();
    const pad = 'x'.repeat(9000);
    await a.raw(JSON.stringify({ v: 1, t: 'req', id: 1, to: 'ABCDEFGHB', pad }));
    expect(a.take()).toEqual([{ v: 1, t: 'err', code: 'too_large' }]);
    expect(a.conn.closedWith).toBeUndefined();
  });

  it('counts bytes, not characters', async () => {
    const w = new World();
    const a = await w.register();
    // About 2850 characters but over 8400 bytes ('€' is 3 bytes in UTF-8).
    const frame = JSON.stringify({ v: 1, t: 'unblock', id: 1, user: 'ABCDEFGHB', pad: '€'.repeat(2800) });
    expect(frame.length).toBeLessThan(8192);
    await a.raw(frame);
    expect(a.take()).toEqual([{ v: 1, t: 'err', code: 'too_large' }]);
  });

  it('refuses invalid JSON and non-objects with bad_request', async () => {
    const w = new World();
    const a = await w.register();
    await a.raw('{nope');
    await a.raw('[1,2]');
    await a.raw('{"t":"req","id":1}');
    expect(a.take()).toEqual([
      { v: 1, t: 'err', code: 'bad_request' },
      { v: 1, t: 'err', code: 'bad_request' },
      { v: 1, t: 'err', re: 1, code: 'bad_request' },
    ]);
  });

  it('answers an unknown type with unknown_type', async () => {
    const w = new World();
    const a = await w.register();
    expect(await a.request('teleport')).toEqual({ v: 1, t: 'err', re: 1, code: 'unknown_type' });
  });

  it('closes with 4008 after too many refused messages', async () => {
    const w = new World({ limits: { maxStrikes: 3 } });
    const a = await w.register();
    for (let i = 0; i < 3; i++) await a.raw('{nope');
    expect(a.conn.closedWith).toBeUndefined();
    await a.raw('{nope');
    expect(a.conn.closedWith?.code).toBe(4008);
  });

  it('forgets old strikes after the strike window', async () => {
    const w = new World({ limits: { maxStrikes: 3 } });
    const a = await w.register();
    for (let i = 0; i < 3; i++) await a.raw('{nope');
    w.clock.advance(60_001);
    for (let i = 0; i < 3; i++) await a.raw('{nope');
    expect(a.conn.closedWith).toBeUndefined();
  });

  it('ignores unknown fields', async () => {
    const w = new World();
    const a = await w.register();
    const r = await a.request('unblock', { user: 'ABCDEFGHB', extra: { deep: [1, 2, 3] } });
    expect(r).toEqual({ v: 1, t: 'ok', re: 1 } satisfies Json);
  });
});
