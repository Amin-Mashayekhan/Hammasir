// Worker entry: GET /v1/ws (WebSocket upgrade) goes to the single Durable Object; GET /healthz is a
// liveness check; everything else is 404. The worker keeps no state and logs nothing.

import type { Env } from './env';

export { RelayObject } from './relay_object';

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);
    if (request.method === 'GET' && url.pathname === '/v1/ws') {
      if (request.headers.get('Upgrade')?.toLowerCase() !== 'websocket') {
        return new Response('expected a WebSocket upgrade', { status: 426, headers: { Upgrade: 'websocket' } });
      }
      const stub = env.RELAY.get(env.RELAY.idFromName('relay'));
      return stub.fetch(request);
    }
    if (request.method === 'GET' && url.pathname === '/healthz') {
      return new Response('ok', { status: 200, headers: { 'content-type': 'text/plain' } });
    }
    return new Response('not found', { status: 404 });
  },
} satisfies ExportedHandler<Env>;
