// The privacy promise of the product (spec 5, rules 1 and 2; spec 4 on `req`). Each test builds its
// own world; time only moves through the fake clock.

import { describe, expect, it } from 'vitest';
import { FakeHost, box, ofType, sealedKey, seededRandom, sid, sig64, World, type Client, type Json } from './helpers';

const NOBODY = 'ABCDEFGHB';

function permutations<T>(xs: T[]): T[][] {
  if (xs.length <= 1) return [xs];
  return xs.flatMap((x, i) => permutations([...xs.slice(0, i), ...xs.slice(i + 1)]).map((p) => [x, ...p]));
}

type Step = (a: Client, target: Client, n: number) => Promise<void>;

const STEPS: Record<string, Step> = {
  share_start: (a, t, n) =>
    a.send({ t: 'share_start', id: 100 + n, sid: sid(1), keys: { [t.userId]: { key: sealedKey(1), sig: sig64(1) } } }),
  key: (a, t, n) => a.send({ t: 'key', id: 200 + n, to: t.userId, sid: sid(1), key: sealedKey(2), sig: sig64(2) }),
  loc: (a, _t, n) => a.send({ t: 'loc', sid: sid(1), seq: n + 1, box: box() }),
  key_req: (a, t, n) => a.send({ t: 'key_req', id: 300 + n, from: t.userId }),
};

describe('core promise', () => {
  it('PROMISE 1: an account that is not matched with A receives nothing from A, whatever the order of messages', async () => {
    for (const order of permutations(Object.keys(STEPS))) {
      for (const history of ['never', 'pending request', 'removed', 'blocked'] as const) {
        const w = new World();
        const a = await w.register();
        const b = await w.register();
        const c = await w.register(); // matched with A: proves forwarding works in the same run
        await w.match(a, c);
        if (history === 'pending request') await b.request('req', { to: a.userId });
        if (history === 'removed' || history === 'blocked') {
          await w.match(a, b);
          await a.request(history === 'removed' ? 'remove' : 'block', { user: b.userId });
        }
        b.take();
        c.take();
        let n = 0;
        for (const step of order) {
          w.clock.advance(3000);
          await STEPS[step]!(a, b, n++);
        }
        expect(b.take(), `${history} / ${order.join(',')}`).toEqual([]);
        expect(c.all().length, `${history} / ${order.join(',')}`).toBeGreaterThan(0);
      }
    }
    // Every order of messages times four histories, each with real signature checks: seconds of
    // work by design. The default limit of 5 s is too close to that on a busy machine.
  }, 60_000);

  it('PROMISE 2: after A removes B (B still connected), A next loc does not reach B, and B gets unmatched', async () => {
    const w = new World();
    const a = await w.register();
    const b = await w.register();
    const c = await w.register();
    await w.match(a, b);
    await w.match(a, c);
    await a.request('share_start', { sid: sid(1), keys: {} });
    await a.send({ t: 'loc', sid: sid(1), seq: 1, box: box() });
    expect(ofType(b.take(), 'loc')).toHaveLength(1);
    c.take();

    await a.request('remove', { user: b.userId });
    expect(b.take()).toEqual([
      { v: 1, t: 'unmatched', userId: a.userId },
      { v: 1, t: 'recipients', online: 0 },
    ]);
    w.clock.advance(3000);
    await a.send({ t: 'loc', sid: sid(1), seq: 2, box: box() });
    await a.request('key', { to: b.userId, sid: sid(1), key: sealedKey(1), sig: sig64(1) });
    await a.request('share_start', { sid: sid(2), keys: { [b.userId]: { key: sealedKey(1), sig: sig64(1) } } });
    expect(b.take()).toEqual([]);
    expect(ofType(c.take(), 'loc')).toHaveLength(1);
    expect(b.conn.open).toBe(true);
  });

  it('PROMISE 2b: the same when B removes A, or when either side blocks', async () => {
    for (const [actor, verb] of [
      ['b', 'remove'],
      ['a', 'block'],
      ['b', 'block'],
    ] as const) {
      const w = new World();
      const a = await w.register();
      const b = await w.register();
      await w.match(a, b);
      await a.request('share_start', { sid: sid(1), keys: {} });
      b.take();
      const x = actor === 'a' ? a : b;
      const y = actor === 'a' ? b : a;
      await x.request(verb, { user: y.userId });
      b.take();
      w.clock.advance(3000);
      await a.send({ t: 'loc', sid: sid(1), seq: 2, box: box() });
      expect(b.take(), `${actor} ${verb}`).toEqual([]);
    }
  });

  it('PROMISE 3: the sender id on a forwarded message comes from the socket, never from the body', async () => {
    const w = new World();
    const a = await w.register();
    const b = await w.register();
    const c = await w.register();
    await w.match(a, b);
    await w.match(c, b);
    await a.request('share_start', { sid: sid(1), keys: {} });
    b.take();

    // A forges C's id in every field a relay could be tempted to trust.
    await a.send({ t: 'loc', sid: sid(1), seq: 1, box: box(), from: c.userId, userId: c.userId, at: 1, extra: 'x' });
    await a.request('key', { to: b.userId, sid: sid(1), key: sealedKey(1), sig: sig64(1), from: c.userId });
    await a.request('key_req', { from: b.userId, userId: c.userId });
    const got = b.take();
    expect(got).toEqual([
      { v: 1, t: 'loc', from: a.userId, sid: sid(1), seq: 1, box: box(), at: w.clock.now() },
      { v: 1, t: 'share_key', from: a.userId, sid: sid(1), key: sealedKey(1), sig: sig64(1) },
      { v: 1, t: 'key_req', from: a.userId },
    ]);
    // Nothing of the body beyond the listed fields is copied.
    expect(JSON.stringify(got)).not.toContain('extra');

    // D, not matched with B, forging A's id (A is matched with B) reaches nobody.
    const d = await w.register();
    await d.request('share_start', { sid: sid(4), keys: { [b.userId]: { key: sealedKey(4), sig: sig64(4) } }, from: a.userId });
    await d.send({ t: 'loc', sid: sid(4), seq: 1, box: box(), from: a.userId });
    expect(b.take()).toEqual([]);
  });

  it('PROMISE 4: after share_stop no sid or location data remains in the store or any socket state', async () => {
    const w = new World();
    const a = await w.register();
    const b = await w.register();
    const c = await w.register();
    await w.match(a, b);
    const theSid = sid(77);
    const theBox = box(400, 42);
    await a.request('share_start', { sid: theSid, keys: { [b.userId]: { key: sealedKey(9), sig: sig64(9) } } });
    for (let i = 1; i <= 5; i++) {
      w.clock.advance(3000);
      await a.send({ t: 'loc', sid: theSid, seq: i, box: theBox });
    }
    expect(ofType(b.take(), 'loc')).toHaveLength(5);
    await a.request('share_stop');

    const st = a.state()!;
    expect(st.sharing).toBeUndefined();
    expect(st.sid).toBeUndefined();
    expect(st.lastLocAt).toBeUndefined();
    for (const conn of w.host.all) {
      const s = conn.attachment ?? '';
      expect(s).not.toContain(theSid);
      expect(s).not.toContain(theBox.slice(0, 40));
      expect(s).not.toContain(sealedKey(9).slice(0, 40));
      expect(s).not.toMatch(/sid|lastLoc|sharing/);
    }
    const dump = w.store.dump();
    expect(dump).not.toContain(theSid);
    expect(dump).not.toContain(theBox.slice(0, 40));
    expect(dump).not.toContain(sealedKey(9).slice(0, 40));
    void c;
  });

  it('PROMISE 4b (property): the store is byte-identical before and after every loc, accepted or refused', async () => {
    const w = new World({ limits: { maxStrikes: 1_000_000 } });
    const a = await w.register();
    const b = await w.register();
    const c = await w.register();
    await w.match(a, b);
    await w.match(a, c);
    await a.request('share_start', { sid: sid(1), keys: {} });
    const random = seededRandom(2024);
    const pick = (n: number) => random(1)[0]! % n;
    let seq = 1;
    let accepted = 0;
    for (let i = 0; i < 300; i++) {
      w.clock.advance([0, 1000, 2499, 2500, 3000, 10_000][pick(6)]!);
      const variant = pick(5);
      const body: Json =
        variant === 0
          ? { t: 'loc', sid: sid(2), seq, box: box() } // wrong sid
          : variant === 1
            ? { t: 'loc', sid: sid(1), seq, box: 'A'.repeat(1025) } // too large
            : variant === 2
              ? { t: 'loc', sid: sid(1), seq: -1, box: box() } // malformed
              : { t: 'loc', sid: sid(1), seq: seq++, box: box(4 * (1 + pick(250)), pick(256)) };
      const before = w.store.dump();
      const bBefore = b.conn.sent.length;
      await a.send(body);
      expect(w.store.dump()).toBe(before);
      if (b.conn.sent.length > bBefore) accepted++;
    }
    expect(accepted).toBeGreaterThan(10);
    expect(a.conn.closedWith).toBeUndefined();
  });

  it('PROMISE 5: loc faster than the limit is dropped and does not reach the recipient; oversize box dropped', async () => {
    const w = new World();
    const a = await w.register();
    const b = await w.register();
    await w.match(a, b);
    await a.request('share_start', { sid: sid(1), keys: {} });
    a.take();
    b.take();

    await a.send({ t: 'loc', sid: sid(1), seq: 1, box: box() });
    expect(ofType(b.take(), 'loc')).toHaveLength(1);

    w.clock.advance(2499); // 3 s minus more than the 500 ms tolerance
    await a.send({ t: 'loc', sid: sid(1), seq: 2, box: box() });
    expect(a.take()).toEqual([{ v: 1, t: 'err', code: 'rate' }]);
    expect(b.take()).toEqual([]);

    w.clock.advance(1); // 2500 ms after the last accepted one: inside the tolerance
    await a.send({ t: 'loc', sid: sid(1), seq: 3, box: box() });
    expect(ofType(b.take(), 'loc')).toEqual([expect.objectContaining({ seq: 3 })]);

    w.clock.advance(3000);
    await a.send({ t: 'loc', sid: sid(1), seq: 4, box: 'A'.repeat(1025) });
    expect(a.take()).toEqual([{ v: 1, t: 'err', code: 'too_large' }]);
    expect(b.take()).toEqual([]);

    // A refused message does not move the window: a valid one right after is accepted.
    await a.send({ t: 'loc', sid: sid(1), seq: 5, box: box(1024) });
    expect(ofType(b.take(), 'loc')).toEqual([expect.objectContaining({ seq: 5, box: box(1024) })]);
  });

  it('PROMISE 6: hibernation: a new Relay over the same store and sockets forwards to the same recipients', async () => {
    const w = new World();
    const a = await w.register();
    const b = await w.register();
    const c = await w.register();
    const d = await w.register();
    await w.match(a, b);
    await w.match(a, c);
    await a.request('share_start', { sid: sid(1), keys: {} });
    for (const x of [b, c, d]) x.take();

    await a.send({ t: 'loc', sid: sid(1), seq: 1, box: box() });
    const before = [b, c, d].map((x) => x.take().map((m) => ({ ...m, at: 0 })));

    // "Wake": fresh registry (no memory shared with the old one, it scans socket states) and a fresh
    // Relay; only the store and the sockets with their serialized state survive.
    const host2 = new FakeHost();
    host2.all.push(...w.host.all);
    w.relay = w.makeRelay(host2);

    w.clock.advance(3000);
    await a.send({ t: 'loc', sid: sid(1), seq: 1, box: box() });
    const after = [b, c, d].map((x) => x.take().map((m) => ({ ...m, at: 0 })));
    expect(after).toEqual(before);
    expect(before[0]).toHaveLength(1);
    expect(before[2]).toEqual([]);

    // The rate window survived in the socket state.
    w.clock.advance(1000);
    await a.send({ t: 'loc', sid: sid(1), seq: 2, box: box() });
    expect(a.take()).toContainEqual({ v: 1, t: 'err', code: 'rate' });

    // And a remove made after the wake takes effect at once.
    await a.request('remove', { user: b.userId });
    b.take();
    w.clock.advance(3000);
    await a.send({ t: 'loc', sid: sid(1), seq: 3, box: box() });
    expect(b.take()).toEqual([]);
    expect(ofType(c.take(), 'loc')).toHaveLength(1);
  });

  it('PROMISE 7: req to a non-existent id, to an id that blocked the sender, and a repeated req give byte-identical replies', async () => {
    const w = new World();
    const a = await w.register();
    const blocker = await w.register();
    const asked = await w.register();
    const plain = await w.register();
    await blocker.request('block', { user: a.userId });
    await a.request('req', { to: asked.userId });
    for (const x of [a, blocker, asked, plain]) x.take();

    const frames: Record<string, string> = {};
    const followUps: Record<string, string[]> = {};
    for (const [name, to] of [
      ['non-existent', NOBODY],
      ['blocked the sender', blocker.userId],
      ['already asked', asked.userId],
      ['new target (for comparison)', plain.userId],
    ] as const) {
      a.nextId = 7; // same request id for every case
      const { raw } = await a.requestRaw('req', { to });
      frames[name] = raw;
      followUps[name] = a.takeRaw().slice(1);
    }
    const all = Object.values(frames);
    expect(new Set(all).size).toBe(1);
    expect(all[0]).toBe('{"v":1,"t":"ok","re":7}');
    for (const f of Object.values(followUps)) expect(f).toEqual([]);
    // Neither the blocker nor the asked account learns anything; only the new target gets `request`.
    expect(blocker.take()).toEqual([]);
    expect(asked.take()).toEqual([]);
    expect(plain.take()).toEqual([{ v: 1, t: 'request', from: a.userId, at: w.clock.now() }]);
  });
});
