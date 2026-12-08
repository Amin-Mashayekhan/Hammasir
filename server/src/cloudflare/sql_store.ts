// Store over Durable Object SQLite (ctx.storage.sql). All calls are synchronous.
//
// Schema (spec 6) with a `schema_version` in `meta`. Migrations are additive only: a rolled-back
// server must still read a newer schema, so an unknown higher version is accepted as is.

import type { MatchRow, RateRow, RequestRow, Store, UserRow } from '../core/types';

type Row = Record<string, SqlStorageValue>;

/** Each entry moves the schema from version i to i + 1. Never edit an entry; only append. */
const MIGRATIONS: ReadonlyArray<readonly string[]> = [
  [
    `CREATE TABLE IF NOT EXISTS users(
       id TEXT PRIMARY KEY,
       sign_pub TEXT NOT NULL,
       enc_pub TEXT NOT NULL,
       created_at INTEGER NOT NULL,
       last_seen_at INTEGER NOT NULL)`,
    `CREATE TABLE IF NOT EXISTS match_requests(
       from_id TEXT NOT NULL,
       to_id TEXT NOT NULL,
       created_at INTEGER NOT NULL,
       PRIMARY KEY(from_id, to_id))`,
    `CREATE INDEX IF NOT EXISTS match_requests_to ON match_requests(to_id)`,
    `CREATE TABLE IF NOT EXISTS matches(
       a_id TEXT NOT NULL,
       b_id TEXT NOT NULL,
       created_at INTEGER NOT NULL,
       PRIMARY KEY(a_id, b_id),
       CHECK(a_id < b_id))`,
    `CREATE INDEX IF NOT EXISTS matches_b ON matches(b_id)`,
    `CREATE TABLE IF NOT EXISTS blocks(
       owner_id TEXT NOT NULL,
       blocked_id TEXT NOT NULL,
       created_at INTEGER NOT NULL,
       PRIMARY KEY(owner_id, blocked_id))`,
    `CREATE INDEX IF NOT EXISTS blocks_blocked ON blocks(blocked_id)`,
    `CREATE TABLE IF NOT EXISTS rate(
       bucket TEXT PRIMARY KEY,
       count INTEGER NOT NULL,
       window_start INTEGER NOT NULL)`,
  ],
  // 2: look-up by signing key, so that a repeated `register` finds its account.
  [`CREATE INDEX IF NOT EXISTS users_sign_pub ON users(sign_pub)`],
];

export const SCHEMA_VERSION = MIGRATIONS.length;

function pair(a: string, b: string): [string, string] {
  return a < b ? [a, b] : [b, a];
}

export class SqlStore implements Store {
  private readonly sql: SqlStorage;

  constructor(private readonly storage: DurableObjectStorage) {
    this.sql = storage.sql;
    this.migrate();
  }

  private migrate(): void {
    this.sql.exec(`CREATE TABLE IF NOT EXISTS meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)`);
    const current = Number(this.getMeta('schema_version') ?? '0');
    for (let v = current; v < MIGRATIONS.length; v++) {
      this.storage.transactionSync(() => {
        for (const stmt of MIGRATIONS[v]!) this.sql.exec(stmt);
        this.setMeta('schema_version', String(v + 1));
      });
    }
  }

  private rows(query: string, ...bindings: SqlStorageValue[]): Row[] {
    return this.sql.exec<Row>(query, ...bindings).toArray();
  }

  private first(query: string, ...bindings: SqlStorageValue[]): Row | undefined {
    return this.rows(query, ...bindings)[0];
  }

  private run(query: string, ...bindings: SqlStorageValue[]): number {
    const cursor = this.sql.exec(query, ...bindings);
    cursor.toArray();
    return cursor.rowsWritten;
  }

  private static userOf(r: Row | undefined): UserRow | undefined {
    if (!r) return undefined;
    return {
      id: String(r.id),
      signPub: String(r.sign_pub),
      encPub: String(r.enc_pub),
      createdAt: Number(r.created_at),
      lastSeenAt: Number(r.last_seen_at),
    };
  }

  getUser(id: string): UserRow | undefined {
    return SqlStore.userOf(
      this.first(`SELECT id, sign_pub, enc_pub, created_at, last_seen_at FROM users WHERE id = ?`, id),
    );
  }

  getUserBySignPub(signPub: string): UserRow | undefined {
    return SqlStore.userOf(
      this.first(
        `SELECT id, sign_pub, enc_pub, created_at, last_seen_at FROM users WHERE sign_pub = ? LIMIT 1`,
        signPub,
      ),
    );
  }

  insertUser(row: UserRow): void {
    this.run(
      `INSERT INTO users(id, sign_pub, enc_pub, created_at, last_seen_at) VALUES (?, ?, ?, ?, ?)`,
      row.id,
      row.signPub,
      row.encPub,
      row.createdAt,
      row.lastSeenAt,
    );
  }

  touchUser(id: string, lastSeenAt: number): void {
    this.run(`UPDATE users SET last_seen_at = ? WHERE id = ?`, lastSeenAt, id);
  }

  deleteUser(id: string): void {
    this.run(`DELETE FROM match_requests WHERE from_id = ? OR to_id = ?`, id, id);
    this.run(`DELETE FROM matches WHERE a_id = ? OR b_id = ?`, id, id);
    this.run(`DELETE FROM blocks WHERE owner_id = ? OR blocked_id = ?`, id, id);
    this.run(`DELETE FROM rate WHERE bucket = ?`, `req:${id}`);
    this.run(`DELETE FROM users WHERE id = ?`, id);
  }

  hasRequest(from: string, to: string): boolean {
    return this.first(`SELECT 1 AS x FROM match_requests WHERE from_id = ? AND to_id = ?`, from, to) !== undefined;
  }

  insertRequest(from: string, to: string, at: number): void {
    this.run(`INSERT OR IGNORE INTO match_requests(from_id, to_id, created_at) VALUES (?, ?, ?)`, from, to, at);
  }

  deleteRequest(from: string, to: string): boolean {
    return this.run(`DELETE FROM match_requests WHERE from_id = ? AND to_id = ?`, from, to) > 0;
  }

  incomingRequests(to: string): RequestRow[] {
    return this.rows(
      `SELECT from_id, created_at FROM match_requests WHERE to_id = ? ORDER BY created_at, from_id`,
      to,
    ).map((r) => ({ from: String(r.from_id), at: Number(r.created_at) }));
  }

  outgoingRequests(from: string): string[] {
    return this.rows(`SELECT to_id FROM match_requests WHERE from_id = ? ORDER BY to_id`, from).map((r) =>
      String(r.to_id),
    );
  }

  matchSince(a: string, b: string): number | undefined {
    const [x, y] = pair(a, b);
    const r = this.first(`SELECT created_at FROM matches WHERE a_id = ? AND b_id = ?`, x, y);
    return r ? Number(r.created_at) : undefined;
  }

  insertMatch(a: string, b: string, at: number): void {
    const [x, y] = pair(a, b);
    this.run(`INSERT OR IGNORE INTO matches(a_id, b_id, created_at) VALUES (?, ?, ?)`, x, y, at);
  }

  deleteMatch(a: string, b: string): boolean {
    const [x, y] = pair(a, b);
    return this.run(`DELETE FROM matches WHERE a_id = ? AND b_id = ?`, x, y) > 0;
  }

  matchesOf(userId: string): MatchRow[] {
    return this.rows(
      `SELECT b_id AS other, created_at FROM matches WHERE a_id = ?
       UNION ALL
       SELECT a_id AS other, created_at FROM matches WHERE b_id = ?
       ORDER BY other`,
      userId,
      userId,
    ).map((r) => ({ userId: String(r.other), since: Number(r.created_at) }));
  }

  countMatches(userId: string): number {
    const r = this.first(`SELECT COUNT(*) AS n FROM matches WHERE a_id = ? OR b_id = ?`, userId, userId);
    return r ? Number(r.n) : 0;
  }

  isBlocked(owner: string, blocked: string): boolean {
    return this.first(`SELECT 1 AS x FROM blocks WHERE owner_id = ? AND blocked_id = ?`, owner, blocked) !== undefined;
  }

  insertBlock(owner: string, blocked: string, at: number): void {
    this.run(`INSERT OR IGNORE INTO blocks(owner_id, blocked_id, created_at) VALUES (?, ?, ?)`, owner, blocked, at);
  }

  deleteBlock(owner: string, blocked: string): boolean {
    return this.run(`DELETE FROM blocks WHERE owner_id = ? AND blocked_id = ?`, owner, blocked) > 0;
  }

  blockedBy(owner: string): string[] {
    return this.rows(`SELECT blocked_id FROM blocks WHERE owner_id = ? ORDER BY blocked_id`, owner).map((r) =>
      String(r.blocked_id),
    );
  }

  getRate(bucket: string): RateRow | undefined {
    const r = this.first(`SELECT count, window_start FROM rate WHERE bucket = ?`, bucket);
    return r ? { count: Number(r.count), windowStart: Number(r.window_start) } : undefined;
  }

  setRate(bucket: string, row: RateRow): void {
    this.run(
      `INSERT INTO rate(bucket, count, window_start) VALUES (?, ?, ?)
       ON CONFLICT(bucket) DO UPDATE SET count = excluded.count, window_start = excluded.window_start`,
      bucket,
      row.count,
      row.windowStart,
    );
  }

  deleteRate(bucket: string): void {
    this.run(`DELETE FROM rate WHERE bucket = ?`, bucket);
  }

  pruneRate(before: number): void {
    this.run(`DELETE FROM rate WHERE window_start < ?`, before);
  }

  getMeta(key: string): string | undefined {
    const r = this.first(`SELECT value FROM meta WHERE key = ?`, key);
    return r ? String(r.value) : undefined;
  }

  setMeta(key: string, value: string): void {
    this.run(
      `INSERT INTO meta(key, value) VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value`,
      key,
      value,
    );
  }

  transaction<T>(fn: () => T): T {
    return this.storage.transactionSync(fn);
  }
}
