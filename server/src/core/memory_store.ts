// In-memory Store for tests and the Node dev host. Same semantics as the SQLite store.

import type { MatchRow, RateRow, RequestRow, Store, UserRow } from './types';

interface Tables {
  users: Map<string, UserRow>;
  /** key `${from}|${to}` */
  requests: Map<string, { from: string; to: string; at: number }>;
  /** key `${a}|${b}` with a < b */
  matches: Map<string, { a: string; b: string; at: number }>;
  /** key `${owner}|${blocked}` */
  blocks: Map<string, { owner: string; blocked: string; at: number }>;
  rate: Map<string, RateRow>;
  meta: Map<string, string>;
}

function emptyTables(): Tables {
  return {
    users: new Map(),
    requests: new Map(),
    matches: new Map(),
    blocks: new Map(),
    rate: new Map(),
    meta: new Map(),
  };
}

function cloneTables(t: Tables): Tables {
  return {
    users: new Map([...t.users].map(([k, v]) => [k, { ...v }])),
    requests: new Map([...t.requests].map(([k, v]) => [k, { ...v }])),
    matches: new Map([...t.matches].map(([k, v]) => [k, { ...v }])),
    blocks: new Map([...t.blocks].map(([k, v]) => [k, { ...v }])),
    rate: new Map([...t.rate].map(([k, v]) => [k, { ...v }])),
    meta: new Map(t.meta),
  };
}

function pair(a: string, b: string): [string, string] {
  return a < b ? [a, b] : [b, a];
}

export class MemoryStore implements Store {
  private t: Tables = emptyTables();

  getUser(id: string): UserRow | undefined {
    const u = this.t.users.get(id);
    return u ? { ...u } : undefined;
  }

  getUserBySignPub(signPub: string): UserRow | undefined {
    for (const u of this.t.users.values()) if (u.signPub === signPub) return { ...u };
    return undefined;
  }

  insertUser(row: UserRow): void {
    if (this.t.users.has(row.id)) throw new Error('user exists');
    this.t.users.set(row.id, { ...row });
  }

  touchUser(id: string, lastSeenAt: number): void {
    const u = this.t.users.get(id);
    if (u) u.lastSeenAt = lastSeenAt;
  }

  deleteUser(id: string): void {
    this.t.users.delete(id);
    for (const [k, r] of this.t.requests) if (r.from === id || r.to === id) this.t.requests.delete(k);
    for (const [k, m] of this.t.matches) if (m.a === id || m.b === id) this.t.matches.delete(k);
    for (const [k, b] of this.t.blocks) if (b.owner === id || b.blocked === id) this.t.blocks.delete(k);
    this.t.rate.delete(`req:${id}`);
  }

  hasRequest(from: string, to: string): boolean {
    return this.t.requests.has(`${from}|${to}`);
  }

  insertRequest(from: string, to: string, at: number): void {
    const k = `${from}|${to}`;
    if (!this.t.requests.has(k)) this.t.requests.set(k, { from, to, at });
  }

  deleteRequest(from: string, to: string): boolean {
    return this.t.requests.delete(`${from}|${to}`);
  }

  incomingRequests(to: string): RequestRow[] {
    const out: RequestRow[] = [];
    for (const r of this.t.requests.values()) if (r.to === to) out.push({ from: r.from, at: r.at });
    return out.sort((x, y) => x.at - y.at || (x.from < y.from ? -1 : 1));
  }

  outgoingRequests(from: string): string[] {
    const out: string[] = [];
    for (const r of this.t.requests.values()) if (r.from === from) out.push(r.to);
    return out.sort();
  }

  matchSince(a: string, b: string): number | undefined {
    const [x, y] = pair(a, b);
    return this.t.matches.get(`${x}|${y}`)?.at;
  }

  insertMatch(a: string, b: string, at: number): void {
    const [x, y] = pair(a, b);
    if (x === y) throw new Error('self match');
    const k = `${x}|${y}`;
    if (!this.t.matches.has(k)) this.t.matches.set(k, { a: x, b: y, at });
  }

  deleteMatch(a: string, b: string): boolean {
    const [x, y] = pair(a, b);
    return this.t.matches.delete(`${x}|${y}`);
  }

  matchesOf(userId: string): MatchRow[] {
    const out: MatchRow[] = [];
    for (const m of this.t.matches.values()) {
      if (m.a === userId) out.push({ userId: m.b, since: m.at });
      else if (m.b === userId) out.push({ userId: m.a, since: m.at });
    }
    return out.sort((x, y) => (x.userId < y.userId ? -1 : 1));
  }

  countMatches(userId: string): number {
    let n = 0;
    for (const m of this.t.matches.values()) if (m.a === userId || m.b === userId) n++;
    return n;
  }

  isBlocked(owner: string, blocked: string): boolean {
    return this.t.blocks.has(`${owner}|${blocked}`);
  }

  insertBlock(owner: string, blocked: string, at: number): void {
    const k = `${owner}|${blocked}`;
    if (!this.t.blocks.has(k)) this.t.blocks.set(k, { owner, blocked, at });
  }

  deleteBlock(owner: string, blocked: string): boolean {
    return this.t.blocks.delete(`${owner}|${blocked}`);
  }

  blockedBy(owner: string): string[] {
    const out: string[] = [];
    for (const b of this.t.blocks.values()) if (b.owner === owner) out.push(b.blocked);
    return out.sort();
  }

  getRate(bucket: string): RateRow | undefined {
    const r = this.t.rate.get(bucket);
    return r ? { ...r } : undefined;
  }

  setRate(bucket: string, row: RateRow): void {
    this.t.rate.set(bucket, { ...row });
  }

  deleteRate(bucket: string): void {
    this.t.rate.delete(bucket);
  }

  pruneRate(before: number): void {
    for (const [k, r] of this.t.rate) if (r.windowStart < before) this.t.rate.delete(k);
  }

  getMeta(key: string): string | undefined {
    return this.t.meta.get(key);
  }

  setMeta(key: string, value: string): void {
    this.t.meta.set(key, value);
  }

  transaction<T>(fn: () => T): T {
    const before = cloneTables(this.t);
    try {
      return fn();
    } catch (e) {
      this.t = before;
      throw e;
    }
  }

  /** Deterministic dump of every table (sorted), for tests that compare store contents byte for byte. */
  dump(): string {
    const sortEntries = <V>(m: Map<string, V>) => [...m.entries()].sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0));
    return JSON.stringify({
      users: sortEntries(this.t.users),
      match_requests: sortEntries(this.t.requests),
      matches: sortEntries(this.t.matches),
      blocks: sortEntries(this.t.blocks),
      rate: sortEntries(this.t.rate),
      meta: sortEntries(this.t.meta),
    });
  }
}
