import { describe, expect, it } from 'vitest';
import { generateId } from '../src/core/ids';
import { ofType, seededRandom, World, type Client } from './helpers';

const NOBODY = 'ABCDEFGHB'; // valid id, no account

/** Gives `userId` n extra matches with accounts that are not connected. */
function fillMatches(w: World, userId: string, n: number, seed = 99): void {
  const random = seededRandom(seed);
  for (let i = 0; i < n; i++) {
    const id = generateId(random);
    w.store.insertUser({ id, signPub: 'x', encPub: 'y', createdAt: 0, lastSeenAt: 0 });
    w.store.insertMatch(userId, id, 1);
  }
}

async function three(w: World): Promise<[Client, Client, Client]> {
  return [await w.register(), await w.register(), await w.register()];
}

describe('req', () => {
  it('validates: bad_id, self', async () => {
    const w = new World();
    const a = await w.register();
    expect(await a.request('req', { to: 'abc' })).toMatchObject({ t: 'err', code: 'bad_id' });
    expect(await a.request('req', { to: 'ABCDEFGHC' })).toMatchObject({ t: 'err', code: 'bad_id' });
    expect(await a.request('req', { to: 42 })).toMatchObject({ t: 'err', code: 'bad_id' });
    expect(await a.request('req', { to: a.userId })).toMatchObject({ t: 'err', code: 'self' });
  });

  it('stores the request and pushes `request` to a connected target', async () => {
    const w = new World();
    const [a, b] = await three(w);
    expect(await a.request('req', { to: b.userId })).toEqual({ v: 1, t: 'ok', re: 1 });
    expect(b.take()).toEqual([{ v: 1, t: 'request', from: a.userId, at: w.clock.now() }]);
    expect(w.store.hasRequest(a.userId, b.userId)).toBe(true);
    // The asker learns nothing else.
    expect(a.take()).toEqual([{ v: 1, t: 'ok', re: 1 }]);
  });

  it('an offline target sees the request in its next state snapshot', async () => {
    const w = new World();
    const [a, b] = await three(w);
    b.disconnect();
    await a.request('req', { to: b.userId });
    const b2 = await w.auth(b.userId, b.keys);
    const state = ofType(b2.all(), 'state')[0]!;
    expect(state.incoming).toEqual([{ from: a.userId, at: w.clock.now() }]);
  });

  it('already_matched', async () => {
    const w = new World();
    const [a, b] = await three(w);
    await w.match(a, b);
    expect(await a.request('req', { to: b.userId })).toMatchObject({ t: 'err', code: 'already_matched' });
  });

  it('match_limit when the sender already has 20 matches', async () => {
    const w = new World();
    const [a, b] = await three(w);
    fillMatches(w, a.userId, 20);
    expect(await a.request('req', { to: b.userId })).toMatchObject({ t: 'err', code: 'match_limit' });
    expect(b.take()).toEqual([]);
  });

  it('at most 10 req per hour, then rate_limited; a new window allows more', async () => {
    const w = new World();
    const a = await w.register();
    for (let i = 0; i < 10; i++) {
      expect(await a.request('req', { to: NOBODY })).toMatchObject({ t: 'ok' });
    }
    expect(await a.request('req', { to: NOBODY })).toMatchObject({ t: 'err', code: 'rate_limited' });
    w.clock.advance(60 * 60 * 1000);
    expect(await a.request('req', { to: NOBODY })).toMatchObject({ t: 'ok' });
  });

  it('ok and nothing else when the target does not exist, blocked the sender, or was already asked', async () => {
    const w = new World();
    const [a, b, c] = await three(w);
    await c.request('block', { user: a.userId });
    c.take();
    await a.request('req', { to: b.userId });
    b.take();

    expect(await a.request('req', { to: NOBODY })).toMatchObject({ t: 'ok' });
    expect(await a.request('req', { to: c.userId })).toMatchObject({ t: 'ok' });
    expect(await a.request('req', { to: b.userId })).toMatchObject({ t: 'ok' });
    expect(b.take()).toEqual([]);
    expect(c.take()).toEqual([]);
    expect(w.store.hasRequest(a.userId, c.userId)).toBe(false);
    expect(w.store.hasRequest(a.userId, NOBODY)).toBe(false);
  });

  it('crossing requests are matched at once; both sides get `matched`', async () => {
    const w = new World();
    const [a, b] = await three(w);
    await a.request('req', { to: b.userId });
    b.take();
    a.take();
    expect(await b.request('req', { to: a.userId })).toEqual({ v: 1, t: 'ok', re: 1 });
    const since = w.clock.now();
    expect(b.take().slice(1)).toEqual([
      {
        v: 1,
        t: 'matched',
        user: { userId: a.userId, signPub: a.keys.signPub, encPub: a.keys.encPub, since, online: true, sharing: false },
      },
      { v: 1, t: 'recipients', online: 1 },
    ]);
    expect(a.take()).toEqual([
      {
        v: 1,
        t: 'matched',
        user: { userId: b.userId, signPub: b.keys.signPub, encPub: b.keys.encPub, since, online: true, sharing: false },
      },
      { v: 1, t: 'recipients', online: 1 },
    ]);
    expect(w.store.matchSince(a.userId, b.userId)).toBe(since);
    expect(w.store.hasRequest(a.userId, b.userId)).toBe(false);
    expect(w.store.hasRequest(b.userId, a.userId)).toBe(false);
  });

  it('crossing request with a full target: ok, no match yet', async () => {
    const w = new World();
    const [a, b] = await three(w);
    await a.request('req', { to: b.userId });
    fillMatches(w, a.userId, 20);
    b.take();
    expect(await b.request('req', { to: a.userId })).toEqual({ v: 1, t: 'ok', re: 1 });
    expect(w.store.matchSince(a.userId, b.userId)).toBeUndefined();
    expect(ofType(a.take(), 'matched')).toEqual([]);
  });
});

describe('cancel', () => {
  it('removes the request and tells the target with request_gone', async () => {
    const w = new World();
    const [a, b] = await three(w);
    await a.request('req', { to: b.userId });
    b.take();
    expect(await a.request('cancel', { to: b.userId })).toEqual({ v: 1, t: 'ok', re: 2 });
    expect(b.take()).toEqual([{ v: 1, t: 'request_gone', from: a.userId }]);
    expect(w.store.hasRequest(a.userId, b.userId)).toBe(false);
  });

  it('ok always; bad_id for a malformed id', async () => {
    const w = new World();
    const a = await w.register();
    expect(await a.request('cancel', { to: NOBODY })).toMatchObject({ t: 'ok' });
    expect(await a.request('cancel', { to: 'nope' })).toMatchObject({ t: 'err', code: 'bad_id' });
  });
});

describe('accept', () => {
  it('makes the match; both get `matched` and `recipients`', async () => {
    const w = new World();
    const [a, b] = await three(w);
    await a.request('req', { to: b.userId });
    a.take();
    b.take();
    expect(await b.request('accept', { from: a.userId })).toEqual({ v: 1, t: 'ok', re: 1 });
    expect(ofType(a.take(), 'matched')[0]).toMatchObject({ user: { userId: b.userId, online: true, sharing: false } });
    expect(ofType(b.take(), 'matched')[0]).toMatchObject({ user: { userId: a.userId, online: true, sharing: false } });
    expect(w.store.matchSince(a.userId, b.userId)).toBeDefined();
    expect(w.store.hasRequest(a.userId, b.userId)).toBe(false);
  });

  it('no_request when there is none', async () => {
    const w = new World();
    const [a, b] = await three(w);
    expect(await b.request('accept', { from: a.userId })).toMatchObject({ t: 'err', code: 'no_request' });
    expect(await b.request('accept', { from: NOBODY })).toMatchObject({ t: 'err', code: 'no_request' });
  });

  it('match_limit when the accepting side is full', async () => {
    const w = new World();
    const [a, b] = await three(w);
    await a.request('req', { to: b.userId });
    fillMatches(w, b.userId, 20);
    expect(await b.request('accept', { from: a.userId })).toMatchObject({ t: 'err', code: 'match_limit' });
    expect(w.store.hasRequest(a.userId, b.userId)).toBe(true);
  });

  it('match_limit when the asking side is full', async () => {
    const w = new World();
    const [a, b] = await three(w);
    await a.request('req', { to: b.userId });
    fillMatches(w, a.userId, 20);
    expect(await b.request('accept', { from: a.userId })).toMatchObject({ t: 'err', code: 'match_limit' });
    expect(w.store.matchSince(a.userId, b.userId)).toBeUndefined();
  });

  it('19 + 1 = 20 is allowed', async () => {
    const w = new World();
    const [a, b] = await three(w);
    await a.request('req', { to: b.userId });
    fillMatches(w, a.userId, 19);
    fillMatches(w, b.userId, 19, 123);
    expect(await b.request('accept', { from: a.userId })).toMatchObject({ t: 'ok' });
    expect(w.store.countMatches(a.userId)).toBe(20);
  });
});

describe('reject', () => {
  it('removes the request and does not tell the asker', async () => {
    const w = new World();
    const [a, b] = await three(w);
    await a.request('req', { to: b.userId });
    a.take();
    expect(await b.request('reject', { from: a.userId })).toEqual({ v: 1, t: 'ok', re: 1 });
    expect(a.take()).toEqual([]);
    expect(w.store.hasRequest(a.userId, b.userId)).toBe(false);
    expect(await b.request('accept', { from: a.userId })).toMatchObject({ code: 'no_request' });
  });

  it('ok always; bad_id', async () => {
    const w = new World();
    const a = await w.register();
    expect(await a.request('reject', { from: NOBODY })).toMatchObject({ t: 'ok' });
    expect(await a.request('reject', { from: '' })).toMatchObject({ t: 'err', code: 'bad_id' });
  });
});

describe('remove', () => {
  it('takes effect at once: ok, then `unmatched` to both sides', async () => {
    const w = new World();
    const [a, b] = await three(w);
    await w.match(a, b);
    expect(await a.request('remove', { user: b.userId })).toMatchObject({ t: 'ok' });
    // The confirmation comes after ok.
    expect(a.take()).toEqual([
      { v: 1, t: 'ok', re: 2 },
      { v: 1, t: 'unmatched', userId: b.userId },
      { v: 1, t: 'recipients', online: 0 },
    ]);
    expect(b.take()).toEqual([
      { v: 1, t: 'unmatched', userId: a.userId },
      { v: 1, t: 'recipients', online: 0 },
    ]);
    expect(w.store.matchSince(a.userId, b.userId)).toBeUndefined();
  });

  it('ok always; bad_id', async () => {
    const w = new World();
    const a = await w.register();
    expect(await a.request('remove', { user: NOBODY })).toEqual({ v: 1, t: 'ok', re: 1 });
    expect(await a.request('remove', { user: 'x' })).toMatchObject({ t: 'err', code: 'bad_id' });
  });
});

describe('block / unblock', () => {
  it('removes the match and pending requests in both directions', async () => {
    const w = new World();
    const [a, b, c] = await three(w);
    await w.match(a, b);
    await a.request('req', { to: c.userId });
    await c.request('req', { to: a.userId }); // crossing: a and c are matched now
    await c.request('remove', { user: a.userId });
    await a.request('req', { to: c.userId }); // a -> c pending
    w.clock.advance(1);
    a.take();
    b.take();
    c.take();

    expect(await a.request('block', { user: b.userId })).toMatchObject({ t: 'ok' });
    expect(ofType(a.take(), 'unmatched')).toEqual([{ v: 1, t: 'unmatched', userId: b.userId }]);
    expect(ofType(b.take(), 'unmatched')).toEqual([{ v: 1, t: 'unmatched', userId: a.userId }]);
    expect(w.store.matchSince(a.userId, b.userId)).toBeUndefined();

    expect(await a.request('block', { user: c.userId })).toMatchObject({ t: 'ok' });
    expect(c.take()).toEqual([{ v: 1, t: 'request_gone', from: a.userId }]);
    expect(w.store.hasRequest(a.userId, c.userId)).toBe(false);
  });

  it('removes the blocked side request to the blocker as well', async () => {
    const w = new World();
    const [a, b] = await three(w);
    await b.request('req', { to: a.userId });
    expect(await a.request('block', { user: b.userId })).toMatchObject({ t: 'ok' });
    expect(w.store.hasRequest(b.userId, a.userId)).toBe(false);
  });

  it('later requests from the blocked account are swallowed', async () => {
    const w = new World();
    const [a, b] = await three(w);
    await a.request('block', { user: b.userId });
    a.take();
    expect(await b.request('req', { to: a.userId })).toEqual({ v: 1, t: 'ok', re: 1 });
    expect(a.take()).toEqual([]);
    expect(w.store.hasRequest(b.userId, a.userId)).toBe(false);
  });

  it('self and bad_id; blocking an id that does not exist is stored like any other', async () => {
    const w = new World();
    const a = await w.register();
    expect(await a.request('block', { user: a.userId })).toMatchObject({ t: 'err', code: 'self' });
    expect(await a.request('block', { user: 'zz' })).toMatchObject({ t: 'err', code: 'bad_id' });
    expect(await a.request('block', { user: NOBODY })).toMatchObject({ t: 'ok' });
    expect(w.store.blockedBy(a.userId)).toEqual([NOBODY]);
  });

  it('the blocked list is part of the state snapshot; unblock removes it', async () => {
    const w = new World();
    const [a, b] = await three(w);
    await a.request('block', { user: b.userId });
    a.disconnect();
    const a2 = await w.auth(a.userId, a.keys);
    expect(ofType(a2.all(), 'state')[0]!.blocked).toEqual([b.userId]);
    expect(await a2.request('unblock', { user: b.userId })).toMatchObject({ t: 'ok' });
    expect(w.store.blockedBy(a.userId)).toEqual([]);
    expect(await a2.request('unblock', { user: b.userId })).toMatchObject({ t: 'ok' });
    expect(await a2.request('unblock', { user: '1' })).toMatchObject({ t: 'err', code: 'bad_id' });
  });
});

describe('delete_account', () => {
  it('bad_request unless confirm is the own id', async () => {
    const w = new World();
    const a = await w.register();
    expect(await a.request('delete_account', { confirm: NOBODY })).toMatchObject({ t: 'err', code: 'bad_request' });
    expect(await a.request('delete_account', {})).toMatchObject({ t: 'err', code: 'bad_request' });
    expect(w.store.getUser(a.userId)).toBeDefined();
  });

  it('notifies matches and asked accounts, removes every row of the user, then closes 1000', async () => {
    const w = new World();
    const [a, b, c] = await three(w);
    const d = await w.register();
    await w.match(a, b);
    await a.request('req', { to: c.userId }); // outgoing
    await d.request('req', { to: a.userId }); // incoming
    await a.request('block', { user: NOBODY });
    await d.request('block', { user: a.userId }); // a is blocked by d
    a.take();
    b.take();
    c.take();

    const reply = await a.request('delete_account', { confirm: a.userId });
    expect(reply).toMatchObject({ t: 'ok' });
    expect(a.conn.closedWith?.code).toBe(1000);
    expect(b.take()).toEqual([
      { v: 1, t: 'unmatched', userId: a.userId },
      { v: 1, t: 'recipients', online: 0 },
    ]);
    expect(c.take()).toEqual([{ v: 1, t: 'request_gone', from: a.userId }]);
    // No row anywhere names the deleted id (users, requests, matches, blocks, rate).
    expect(w.store.dump()).not.toContain(a.userId);
    // Late close event: nothing more is sent.
    a.disconnect();
    expect(b.take()).toEqual([]);
  });

  it('the deleted account can no longer log in', async () => {
    const w = new World();
    const a = await w.register();
    await a.request('delete_account', { confirm: a.userId });
    await expect(w.auth(a.userId, a.keys)).rejects.toThrow(/unknown_user/);
  });
});

describe('presence and recipients', () => {
  it('a match connecting and disconnecting is pushed with presence and recipients', async () => {
    const w = new World();
    const [a, b] = await three(w);
    await w.match(a, b);
    b.disconnect();
    expect(a.take()).toEqual([
      { v: 1, t: 'presence', userId: b.userId, online: false, sharing: false },
      { v: 1, t: 'recipients', online: 0 },
    ]);
    const b2 = await w.auth(b.userId, b.keys);
    expect(a.take()).toEqual([
      { v: 1, t: 'presence', userId: b.userId, online: true, sharing: false },
      { v: 1, t: 'recipients', online: 1 },
    ]);
    const state = ofType(b2.all(), 'state')[0]!;
    expect(state.matches).toEqual([
      { userId: a.userId, signPub: a.keys.signPub, encPub: a.keys.encPub, since: expect.any(Number), online: true, sharing: false },
    ]);
    expect(state.recipients).toBe(1);
  });

  it('the snapshot shows a sharing match as sharing', async () => {
    const w = new World();
    const [a, b] = await three(w);
    await w.match(a, b);
    await a.request('share_start', { sid: 'AAAAAAAAAAAAAAAAAAAAAA', keys: {} });
    b.disconnect();
    const b2 = await w.auth(b.userId, b.keys);
    expect(ofType(b2.all(), 'state')[0]!.matches).toMatchObject([{ userId: a.userId, online: true, sharing: true }]);
  });
});
