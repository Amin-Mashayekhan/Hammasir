// Development host: the same core over the `ws` package and the in-memory store, so the app can be
// run end to end on a developer machine without a Cloudflare account. Not for production: all data is
// lost when the process stops.
//
//   npm run dev:node            (PORT=8787 by default, HOST=127.0.0.1)

import { createHash, randomBytes } from 'node:crypto';
import { createServer, type Server } from 'node:http';
import type { AddressInfo } from 'node:net';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { WebSocketServer, type WebSocket } from 'ws';
import { MapConns } from '../core/map_conns';
import { MemoryStore } from '../core/memory_store';
import { Relay } from '../core/relay';
import type { AppInfo, Limits } from '../core/types';

export interface DevServerOptions {
  port?: number;
  host?: string;
  app?: AppInfo;
  limits?: Partial<Limits>;
}

export interface DevServer {
  server: Server;
  port: number;
  url: string;
  close(): Promise<void>;
}

export function startDevServer(options: DevServerOptions = {}): Promise<DevServer> {
  const host = options.host ?? '127.0.0.1';
  const store = new MemoryStore();
  const conns = new MapConns();
  const salt = randomBytes(32);
  const relay = new Relay({
    store,
    conns,
    clock: { now: () => Date.now() },
    random: (n) => new Uint8Array(randomBytes(n)),
    app: options.app ?? { min: '0.1.0', latest: '0.1.0', url: '' },
    limits: options.limits,
  });

  const server = createServer((req, res) => {
    const path = new URL(req.url ?? '/', 'http://localhost').pathname;
    if (req.method === 'GET' && path === '/healthz') {
      res.writeHead(200, { 'content-type': 'text/plain' }).end('ok');
      return;
    }
    if (req.method === 'GET' && path === '/v1/ws') {
      res.writeHead(426, { 'content-type': 'text/plain', upgrade: 'websocket' }).end('expected a WebSocket upgrade');
      return;
    }
    res.writeHead(404, { 'content-type': 'text/plain' }).end('not found');
  });

  // maxPayload above the protocol limit so oversize frames reach the core and get err/too_large.
  const wss = new WebSocketServer({ noServer: true, maxPayload: 64 * 1024 });

  server.on('upgrade', (req, socket, head) => {
    const path = new URL(req.url ?? '/', 'http://localhost').pathname;
    if (req.method !== 'GET' || path !== '/v1/ws') {
      socket.end('HTTP/1.1 404 Not Found\r\nConnection: close\r\n\r\n');
      return;
    }
    wss.handleUpgrade(req, socket, head, (ws: WebSocket) => {
      const address = req.socket.remoteAddress ?? '';
      const addressHash = createHash('sha256').update(salt).update(address).digest('base64url');
      const conn = conns.create({
        send: (text) => {
          if (ws.readyState === ws.OPEN) ws.send(text);
        },
        close: (code, reason) => ws.close(code, reason),
      });
      ws.on('message', (data, isBinary) => {
        if (isBinary) return; // binary frames are ignored (spec 1)
        const text = Array.isArray(data) ? Buffer.concat(data).toString('utf8') : Buffer.from(data as ArrayBuffer).toString('utf8');
        void relay.onMessage(conn, text);
      });
      ws.on('close', () => relay.onClose(conn));
      ws.on('error', () => relay.onClose(conn));
      relay.onOpen(conn, addressHash);
    });
  });

  return new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(options.port ?? 8787, host, () => {
      const port = (server.address() as AddressInfo).port;
      resolve({
        server,
        port,
        url: `ws://${host}:${port}/v1/ws`,
        close: () =>
          new Promise<void>((done) => {
            for (const client of wss.clients) client.terminate();
            wss.close();
            server.close(() => done());
          }),
      });
    });
  });
}

const samePath = (a: string, b: string) => {
  const na = resolve(a);
  const nb = resolve(b);
  return process.platform === 'win32' ? na.toLowerCase() === nb.toLowerCase() : na === nb;
};
const isMain = process.argv[1] !== undefined && samePath(fileURLToPath(import.meta.url), process.argv[1]);
if (isMain) {
  const port = Number(process.env.PORT ?? '8787');
  const host = process.env.HOST ?? '127.0.0.1';
  // On a developer machine every test device comes from the same address, so the production limit
  // of a few new accounts per address per day is used up within minutes. REGISTER_LIMIT sets it.
  const registersPerWindow = Number(process.env.REGISTER_LIMIT ?? '1000');
  startDevServer({ port, host, limits: { registersPerWindow } }).then(
    (s) => console.log(`relay listening on ${s.url}`),
    (e: unknown) => {
      console.error('relay failed to start:', e instanceof Error ? e.message : String(e));
      process.exit(1);
    },
  );
}
