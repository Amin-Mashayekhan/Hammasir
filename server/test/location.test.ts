import { describe, expect, it } from 'vitest';
import { generateId } from '../src/core/ids';
import { box, ofType, sealedKey, seededRandom, sid, sig64, World } from './helpers';

async function pairWorld() {
  const w = new World();
  const a = await w.register();
  const b = await w.register();
  const c = await w.register(); // not matched with a
  await w.match(a, b);
  c.take();
  return { w, a, b, c };
}

describe('share_start', () => {
  it('forwards keys only to matched and connected ids, then presence sharing:true', async () => {
    const { w, a, b, c } = await pairWorld();
    const d = await w.register();
    await w.match(a, d);
    d.disconnect();
    a.take();
    b.take();
    const keys = {
      [b.userId]: { key: sealedKey(1), sig: sig64(1) },
      [c.userId]: { key: sealedKey(2), sig: sig64(2) }, // not matched
      [d.userId]: { key: sealedKey(3), sig: sig64(3) }, // matched, offline
      'not-an-id': { key: sealedKey(4), sig: sig64(4) },
    };
    expect(await a.request('share_start', { sid: sid(1), keys })).toEqual({ v: 1, t: 'ok', re: 3 });
    expect(b.take()).toEqual([
      { v: 1, t: 'share_key', from: a.userId, sid: sid(1), key: sealedKey(1), sig: sig64(1) },
      { v: 1, t: 'presence', userId: a.userId, online: true, sharing: true },
    ]);
    expect(c.take()).toEqual([]);
    expect(a.state()).toMatchObject({ sharing: true, sid: sid(1) });
  });

  it('accepts a share_start with keys for 20 matches (about 5 kB)', async () => {
    const w = new World();
    const a = await w.register();
    const b = await w.register();
    const c = await w.register();
    await w.match(a, b);
    await w.match(a, c);
    const random = seededRandom(5);
    const ids = [b.userId, c.userId];
    while (ids.length < 20) {
      const id = generateId(random);
      w.store.insertUser({ id, signPub: 'p', encPub: 'q', createdAt: 0, lastSeenAt: 0 });
      w.store.insertMatch(a.userId, id, 0);
      ids.push(id);
    }
    const keys = Object.fromEntries(ids.map((id, i) => [id, { key: sealedKey(i), sig: sig64(i) }]));
    for (const k of Object.values(keys)) {
      expect(k.key).toHaveLength(107);
      expect(k.sig).toHaveLength(86);
    }
    const frame = JSON.stringify({ v: 1, t: 'share_start', id: 50, sid: sid(9), keys });
    const bytes = new TextEncoder().encode(frame).length;
    expect(bytes).toBeGreaterThan(4000);
    expect(bytes).toBeLessThanOrEqual(8192);
    a.take();
    b.take();
    c.take();
    await a.raw(frame);
    expect(a.take()).toEqual([{ v: 1, t: 'ok', re: 50 }]);
    expect(ofType(b.take(), 'share_key')).toEqual([
      { v: 1, t: 'share_key', from: a.userId, sid: sid(9), key: sealedKey(0), sig: sig64(0) },
    ]);
    expect(ofType(c.take(), 'share_key')).toHaveLength(1);
  });

  it('a frame of 9000 bytes is refused with too_large', async () => {
    const { a, b } = await pairWorld();
    const keys: Record<string, { key: string; sig: string }> = {};
    const random = seededRandom(8);
    while (JSON.stringify(keys).length < 9000) keys[generateId(random)] = { key: sealedKey(1), sig: sig64(1) };
    keys[b.userId] = { key: sealedKey(1), sig: sig64(1) };
    const frame = JSON.stringify({ v: 1, t: 'share_start', id: 1, sid: sid(1), keys });
    expect(new TextEncoder().encode(frame).length).toBeGreaterThan(9000);
    b.take();
    await a.raw(frame);
    expect(a.take()).toEqual([{ v: 1, t: 'err', code: 'too_large' }]);
    expect(b.take()).toEqual([]);
    expect(a.state()?.sharing).toBeUndefined();
  });

  it('refuses a malformed sid or key with bad_request', async () => {
    const { a } = await pairWorld();
    expect(await a.request('share_start', { sid: 'short', keys: {} })).toMatchObject({ code: 'bad_request' });
    expect(await a.request('share_start', { sid: sid(1) })).toMatchObject({ code: 'bad_request' });
    expect(await a.request('share_start', { sid: sid(1), keys: { X: { key: 'k', sig: sig64(1) } } })).toMatchObject({
      code: 'bad_request',
    });
    expect(a.state()?.sharing).toBeUndefined();
  });

  it('a second share_start replaces the sid (rotation); the old sid is refused', async () => {
    const { w, a, b } = await pairWorld();
    await a.request('share_start', { sid: sid(1), keys: {} });
    await a.request('share_start', { sid: sid(2), keys: {} });
    a.take();
    b.take();
    await a.send({ t: 'loc', sid: sid(1), seq: 1, box: box() });
    expect(a.take()).toEqual([{ v: 1, t: 'err', code: 'not_sharing' }]);
    await a.send({ t: 'loc', sid: sid(2), seq: 1, box: box() });
    expect(b.take()).toEqual([{ v: 1, t: 'loc', from: a.userId, sid: sid(2), seq: 1, box: box(), at: w.clock.now() }]);
  });
});

describe('key and key_req', () => {
  it('key is forwarded only when matched, connected and for the current sid; ok either way', async () => {
    const { a, b, c } = await pairWorld();
    await a.request('share_start', { sid: sid(1), keys: {} });
    b.take();
    const ok = { v: 1, t: 'ok' };
    expect(await a.request('key', { to: b.userId, sid: sid(1), key: sealedKey(5), sig: sig64(5) })).toMatchObject(ok);
    expect(b.take()).toEqual([{ v: 1, t: 'share_key', from: a.userId, sid: sid(1), key: sealedKey(5), sig: sig64(5) }]);
    expect(await a.request('key', { to: b.userId, sid: sid(2), key: sealedKey(5), sig: sig64(5) })).toMatchObject(ok);
    expect(await a.request('key', { to: c.userId, sid: sid(1), key: sealedKey(5), sig: sig64(5) })).toMatchObject(ok);
    expect(b.take()).toEqual([]);
    expect(c.take()).toEqual([]);
  });

  it('key without sharing is not forwarded', async () => {
    const { a, b } = await pairWorld();
    expect(await a.request('key', { to: b.userId, sid: sid(1), key: sealedKey(5), sig: sig64(5) })).toMatchObject({
      t: 'ok',
    });
    expect(b.take()).toEqual([]);
  });

  it('key_req reaches only a matched, connected account; ok either way', async () => {
    const { a, b, c } = await pairWorld();
    expect(await b.request('key_req', { from: a.userId })).toMatchObject({ t: 'ok' });
    expect(a.take()).toEqual([{ v: 1, t: 'key_req', from: b.userId }]);
    expect(await c.request('key_req', { from: a.userId })).toMatchObject({ t: 'ok' });
    expect(a.take()).toEqual([]);
  });
});

describe('loc', () => {
  it('is forwarded to every connected match with from, sid, seq, box and server time; no reply', async () => {
    const { w, a, b, c } = await pairWorld();
    const d = await w.register();
    await w.match(a, d);
    await a.request('share_start', { sid: sid(1), keys: {} });
    a.take();
    b.take();
    d.take();
    w.clock.advance(1234);
    await a.send({ t: 'loc', sid: sid(1), seq: 1, box: box(200) });
    const expected = { v: 1, t: 'loc', from: a.userId, sid: sid(1), seq: 1, box: box(200), at: w.clock.now() };
    expect(b.take()).toEqual([expected]);
    expect(d.take()).toEqual([expected]);
    expect(c.take()).toEqual([]);
    expect(a.take()).toEqual([]);
  });

  it('not_sharing without share_start', async () => {
    const { a, b } = await pairWorld();
    await a.send({ t: 'loc', sid: sid(1), seq: 1, box: box() });
    expect(a.take()).toEqual([{ v: 1, t: 'err', code: 'not_sharing' }]);
    expect(b.take()).toEqual([]);
  });

  it('refuses a malformed seq or box', async () => {
    const { a, b } = await pairWorld();
    await a.request('share_start', { sid: sid(1), keys: {} });
    a.take();
    b.take();
    await a.send({ t: 'loc', sid: sid(1), seq: 0, box: box() });
    await a.send({ t: 'loc', sid: sid(1), seq: 1, box: 'not base64!' });
    expect(a.take()).toEqual([
      { v: 1, t: 'err', code: 'bad_request' },
      { v: 1, t: 'err', code: 'bad_request' },
    ]);
    expect(b.take()).toEqual([]);
  });
});

describe('share_stop and close', () => {
  it('share_stop clears the mark and pushes presence sharing:false', async () => {
    const { a, b } = await pairWorld();
    await a.request('share_start', { sid: sid(1), keys: {} });
    b.take();
    expect(await a.request('share_stop')).toMatchObject({ t: 'ok' });
    expect(b.take()).toEqual([{ v: 1, t: 'presence', userId: a.userId, online: true, sharing: false }]);
    await a.send({ t: 'loc', sid: sid(1), seq: 2, box: box() });
    expect(ofType(a.take(), 'err')).toEqual([{ v: 1, t: 'err', code: 'not_sharing' }]);
  });

  it('closing a sharing socket gives matches presence online:false sharing:false', async () => {
    const { a, b } = await pairWorld();
    await a.request('share_start', { sid: sid(1), keys: {} });
    b.take();
    a.disconnect();
    expect(b.take()).toEqual([
      { v: 1, t: 'presence', userId: a.userId, online: false, sharing: false },
      { v: 1, t: 'recipients', online: 0 },
    ]);
  });
});
