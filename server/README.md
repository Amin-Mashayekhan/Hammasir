# Hammasir relay

The relay server for protocol v1. Behaviour is defined only by `../protocol/PROTOCOL.md`.

It runs on Cloudflare Workers with exactly one SQLite-backed Durable Object (`RelayObject`, reached
via `idFromName('relay')`) using the WebSocket Hibernation API. A Node host with an in-memory store
exists for local development.

## Layout

```
src/core/          host-agnostic protocol logic (no Cloudflare types, no clock/random/timers)
  relay.ts         Relay: onOpen / onMessage / onClose
  types.ts         Store, Conn, Conns, Clock, RandomBytes, Limits (+ defaults), AppInfo, ConnState
  memory_store.ts  in-memory Store (tests, dev host)
  map_conns.ts     in-memory Conns registry (dev host)
  ids.ts           user ids and check character
  ed25519.ts       WebCrypto Ed25519 verification
  b64url.ts        strict base64url without padding
src/cloudflare/
  worker.ts        fetch: GET /v1/ws -> the Durable Object, GET /healthz -> "ok", else 404
  relay_object.ts  the Durable Object (hibernation handlers, attachments, lazy userId index)
  sql_store.ts     Store over ctx.storage.sql, schema_version in meta, additive migrations
  platform.ts      the only place reading the clock / random source for the glue
src/node/dev_server.ts   dev host (ws package + MemoryStore)
scripts/check-forbidden.mjs
test/              vitest (core, vectors, dev host); test/workers/ runs inside workerd
```

## Commands

```
npm install               # exact versions, package-lock.json committed
npm test                  # check:forbidden + typecheck + Node tests + Workers integration test
npm run test:node         # Node tests only
npm run test:workers      # Workers integration test only (workerd via @cloudflare/vitest-plugin)
npm run check:forbidden   # fails on Date.now / new Date( / Math.random / setTimeout / setInterval
                          # in src/core and src/cloudflare/relay_object.ts
npm run typecheck
npm run dev:node          # dev host on ws://127.0.0.1:8787/v1/ws (PORT, HOST to change)
                          # allows 1000 new accounts a day per address (REGISTER_LIMIT);
                          # the deployed relay allows 5
npm run build:check       # wrangler deploy --dry-run: bundles locally, uploads nothing
```

## Zero-cost rules for the Durable Object

- Only the WebSocket Hibernation API (`ctx.acceptWebSocket`, `webSocketMessage`, `webSocketClose`,
  `webSocketError`). `ping` -> `pong` is a runtime auto-response and does not wake the object.
- No `setTimeout`, `setInterval`, alarms, outbound `fetch`, or long awaits. The handshake timeout is
  checked when the next message arrives, not with a timer.
- Per-socket state lives in the socket attachment (`serializeAttachment`); the userId -> socket index
  is rebuilt from `ctx.getWebSockets()` after a wake.
- Every forwarding decision (`loc`, `share_key`, `key_req`) reads `matches` from SQLite for that very
  message. Nothing about a location is written to storage or logged; `observability` is off.

## Running the dev host

```
npm install
npm run dev:node
# relay listening on ws://127.0.0.1:8787/v1/ws
```

Data is kept in memory and lost when the process stops. `GET /healthz` returns `ok`.

## Deploying (owner only)

Deployment needs the owner's Cloudflare account; nothing in this repository deploys on its own.

```
npx wrangler login        # once, as the owner
npx wrangler deploy       # creates the Worker and the SQLite Durable Object (migration tag v1)
```

`wrangler.jsonc` declares `RelayObject` under `new_sqlite_classes` (required on the free plan). Set
`APP_MIN_VERSION`, `APP_LATEST_VERSION` and `APP_URL` in `vars` for `hello.app`. The address salt for
the register limit is created inside the object on first start and never leaves it.

Never edit or remove the existing migration entry; schema changes go into `src/cloudflare/sql_store.ts`
as new, additive steps.
