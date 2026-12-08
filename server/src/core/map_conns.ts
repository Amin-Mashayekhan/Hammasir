// A Conns registry for hosts that keep sockets in memory (Node dev host, tests). The index is updated
// only through Conn.setState, so the registry always agrees with the per-socket state, exactly as the
// Durable Object glue rebuilds its index from socket attachments.

import type { Conn, Conns, ConnState } from './types';

export interface Transport {
  send(text: string): void;
  close(code: number, reason: string): void;
}

export class MapConns implements Conns {
  private readonly index = new Map<string, MapConn>();

  byUser(userId: string): Conn | undefined {
    return this.index.get(userId);
  }

  /** Creates a Conn bound to this registry. */
  create(transport: Transport): MapConn {
    return new MapConn(this, transport);
  }

  /** @internal */
  reindex(conn: MapConn, prev: ConnState | undefined, next: ConnState): void {
    if (prev?.userId && this.index.get(prev.userId) === conn) this.index.delete(prev.userId);
    if (next.userId && !next.closed) this.index.set(next.userId, conn);
  }

  /** Number of indexed (authenticated, open) sockets. */
  get size(): number {
    return this.index.size;
  }
}

export class MapConn implements Conn {
  private state: ConnState | undefined;

  constructor(
    private readonly registry: MapConns,
    private readonly transport: Transport,
  ) {}

  send(text: string): void {
    this.transport.send(text);
  }

  close(code: number, reason: string): void {
    this.transport.close(code, reason);
  }

  getState(): ConnState | undefined {
    // A copy: the state is only changed through setState, as with a serialized attachment.
    return this.state ? (JSON.parse(JSON.stringify(this.state)) as ConnState) : undefined;
  }

  setState(state: ConnState): void {
    const next = JSON.parse(JSON.stringify(state)) as ConnState;
    this.registry.reindex(this, this.state, next);
    this.state = next;
  }
}
