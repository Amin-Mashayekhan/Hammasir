# 0009 — The relay: one Cloudflare Worker with one Durable Object

Status: accepted, 2026-12-08. Follows the plan.

## Situation

The relay must cost nothing at the size the owner expects, keep connections open for live positions, and store as little as possible.

## Decision

- One Worker passes `GET /v1/ws` to a single Durable Object with SQLite storage. The object uses the WebSocket Hibernation API only: no timers, no alarms, no outgoing requests. `ping` is answered by the runtime without waking the object.
- The protocol logic (`server/src/core`) knows nothing about Cloudflare. It runs unchanged in a Node development host with an in-memory store (`npm run dev:node`), which is what local end-to-end checks use.
- Stored: accounts (id, two public keys, day of last use), matches, pending requests, blocks, and salted hashes of addresses for the limit on new accounts. Never stored or logged: positions, session keys, nicknames, addresses in clear.
- For every forwarded position the object reads from storage whether the two accounts are matched now. Removal therefore takes effect with the next frame.
- `register` is safe to repeat: the same two public keys get the account they already have. A client whose answer was lost does not create a second account.
- Logging and metrics are off (`observability: false`, `send_metrics: false`).

## Consequences

- One object is one point of failure and has a ceiling on connections and requests; the plan accepts that for the expected size. Splitting by region or by group is a protocol change.
- All data sits in one place the owner controls and can delete.
- With logging off, a fault in production is hard to study. The only signal is a count of internal errors.
- Details chosen by the builder beyond the protocol text: an unknown id and a bad signature get the same answer; 20 bad frames in 60 s close the connection; last use is kept to the day; a request to `/v1/ws` that is not a WebSocket gets status 426.

## Not checked

The server has never been deployed. Its tests run in Node and inside the Workers runtime on the developer machine (`npm test`). Cost under real use (step S7 of the plan) and behaviour of hibernation with real connections were not measured. Deploying is the owner's step.
