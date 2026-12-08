// The one Durable Object of the relay (idFromName('relay')).
//
// Zero-cost rules: WebSocket Hibernation API only (ctx.acceptWebSocket + webSocket* handlers);
// no timers, no alarms, no outbound fetch, nothing awaited that keeps the object awake. `ping` is
// answered by the runtime's auto-response without waking the object. Per-socket state lives in the
// socket attachment; the userId -> socket index is rebuilt lazily from the attachments after a wake.

import { DurableObject } from 'cloudflare:workers';
import { b64urlEncode } from '../core/b64url';
import { Relay } from '../core/relay';
import type { AppInfo, Conn, Conns, ConnState } from '../core/types';
import type { Env } from './env';
import { cryptoRandom, systemClock } from './platform';
import { SqlStore } from './sql_store';

const SALT_KEY = 'address_salt';
const encoder = new TextEncoder();

class WsConn implements Conn {
  constructor(
    private readonly owner: RelayObject,
    readonly ws: WebSocket,
  ) {}

  send(text: string): void {
    this.ws.send(text);
  }

  close(code: number, reason: string): void {
    try {
      this.ws.close(code, reason);
    } catch {
      // already closing
    }
  }

  getState(): ConnState | undefined {
    try {
      return (this.ws.deserializeAttachment() as ConnState | null) ?? undefined;
    } catch {
      return undefined;
    }
  }

  setState(state: ConnState): void {
    const prev = this.getState();
    try {
      this.ws.serializeAttachment(state);
    } catch {
      // A socket that is already gone cannot keep an attachment; the index below still forgets it.
    }
    this.owner.reindex(this.ws, prev, state);
  }
}

export class RelayObject extends DurableObject<Env> implements Conns {
  private readonly store: SqlStore;
  private readonly relay: Relay;
  private readonly salt: string;
  /** userId -> socket. Null after a wake until first needed. */
  private index: Map<string, WebSocket> | null = null;
  private readonly wrappers = new WeakMap<WebSocket, WsConn>();

  constructor(ctx: DurableObjectState, env: Env) {
    super(ctx, env);
    this.store = new SqlStore(ctx.storage);
    let salt = this.store.getMeta(SALT_KEY);
    if (!salt) {
      salt = b64urlEncode(cryptoRandom(32));
      this.store.setMeta(SALT_KEY, salt);
    }
    this.salt = salt;
    // Answered by the runtime without waking the object.
    ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair('ping', 'pong'));
    const app: AppInfo = {
      min: env.APP_MIN_VERSION ?? '0.1.0',
      latest: env.APP_LATEST_VERSION ?? '0.1.0',
      url: env.APP_URL ?? '',
    };
    this.relay = new Relay({
      store: this.store,
      conns: this,
      clock: systemClock,
      random: cryptoRandom,
      app,
      // Counters and error codes only. Only unexpected internal errors are logged.
      onEvent: (name) => {
        if (name === 'error:internal') console.error('relay error: internal');
      },
    });
  }

  async fetch(request: Request): Promise<Response> {
    if (request.headers.get('Upgrade')?.toLowerCase() !== 'websocket') {
      return new Response('expected a WebSocket upgrade', { status: 426 });
    }
    const addressHash = await this.addressHash(request.headers.get('CF-Connecting-IP') ?? '');
    const pair = new WebSocketPair();
    const [client, server] = Object.values(pair) as [WebSocket, WebSocket];
    this.ctx.acceptWebSocket(server);
    this.relay.onOpen(this.wrap(server), addressHash);
    return new Response(null, { status: 101, webSocket: client });
  }

  async webSocketMessage(ws: WebSocket, message: string | ArrayBuffer): Promise<void> {
    if (typeof message !== 'string') return; // binary frames are ignored (spec 1)
    await this.relay.onMessage(this.wrap(ws), message);
  }

  async webSocketClose(ws: WebSocket, code: number, reason: string, _wasClean: boolean): Promise<void> {
    this.relay.onClose(this.wrap(ws));
    // Complete the closing handshake (docs: reply with close() in webSocketClose()).
    try {
      if (code === 1000 || (code >= 3000 && code <= 4999)) ws.close(code, reason);
      else ws.close();
    } catch {
      // already closed
    }
  }

  async webSocketError(ws: WebSocket, _error: unknown): Promise<void> {
    this.relay.onClose(this.wrap(ws));
  }

  // ---- Conns

  byUser(userId: string): Conn | undefined {
    const ws = this.ensureIndex().get(userId);
    return ws ? this.wrap(ws) : undefined;
  }

  /** Called by WsConn.setState so the index always agrees with the attachments. */
  reindex(ws: WebSocket, prev: ConnState | undefined, next: ConnState): void {
    const index = this.ensureIndex();
    if (prev?.userId && index.get(prev.userId) === ws) index.delete(prev.userId);
    if (next.userId && !next.closed) index.set(next.userId, ws);
  }

  private ensureIndex(): Map<string, WebSocket> {
    if (this.index) return this.index;
    const index = new Map<string, WebSocket>();
    for (const ws of this.ctx.getWebSockets()) {
      let st: ConnState | null = null;
      try {
        st = ws.deserializeAttachment() as ConnState | null;
      } catch {
        st = null;
      }
      if (st?.userId && !st.closed) index.set(st.userId, ws);
    }
    this.index = index;
    return index;
  }

  private wrap(ws: WebSocket): WsConn {
    let c = this.wrappers.get(ws);
    if (!c) {
      c = new WsConn(this, ws);
      this.wrappers.set(ws, c);
    }
    return c;
  }

  /** SHA-256(per-deployment salt | address), base64url. The address itself is never stored or logged. */
  private async addressHash(address: string): Promise<string> {
    const digest = await crypto.subtle.digest('SHA-256', encoder.encode(`${this.salt}|${address}`));
    return b64urlEncode(new Uint8Array(digest));
  }
}
