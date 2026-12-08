# Hammasir relay protocol, version 1

This file is the single source of truth for what travels between the app and the relay server. The
Dart client (`packages/lm_core/lib/src/protocol/`) and the TypeScript server (`server/src/core/`) are
both written from it, and the files in `protocol/vectors/` are checked by tests on both sides.

The relay is **not trusted**. It is designed so that it never sees a position, a session key, a name or
a nickname, and so that it stores nothing about where anyone is or was.

## 1. Transport and framing

- One WebSocket per client: `GET /v1/ws` with `Upgrade: websocket`. Everything (matching, presence,
  live location) goes through this one socket. Reason: on the free plan every new connection costs a
  whole request, while an incoming WebSocket message costs one twentieth of one.
- Every frame is a UTF-8 **text** frame holding one JSON object. Binary frames are ignored.
- Every object has `"v"` (protocol version, an integer) and `"t"` (message type, a string).
- Binary values are **base64url without padding** (RFC 4648 §5). Times are integer milliseconds since
  the Unix epoch, UTC, from the **server's** clock unless said otherwise.
- A frame longer than **8192 bytes** (UTF-8) is dropped and answered with `err`/`too_large`. The limit
  is set by the largest legitimate frame: a `share_start` that carries sealed keys for 20 matches is
  about 5 kB. A `loc` has its own, much smaller limit (§5).
- Unknown fields are ignored. An unknown `t` is answered with `err`/`unknown_type`.
- The server answers WebSocket-level pings itself; the client may send the text frame `ping` and gets
  the text frame `pong` (handled without waking the server object). These two frames are the only
  non-JSON frames.

### Requests and replies

A client message that has an integer `"id"` is a request. The server answers each request exactly once:

```json
{"v":1,"t":"ok","re":7, "...": "result fields"}
{"v":1,"t":"err","re":7,"code":"match_limit","detail":"optional text for logs"}
```

`loc` is the only client message without an `id`; it gets no reply unless it is refused (then an `err`
without `re`). Server pushes have no `re`.

### Versions

The server supports a set of versions (now `{1}`) and must keep accepting the previous one after a new
one is added. A message with an unsupported `v` is answered with
`{"v":1,"t":"err","code":"version","min":1,"max":1}` and the socket is closed with code 4001.

### Close codes

| Code | Meaning | Client reaction |
|---|---|---|
| 4001 | protocol version not supported | stop reconnecting; tell the user to update the app |
| 4002 | authentication failed / account does not exist | stop reconnecting; account screen says so |
| 4003 | replaced by a newer connection of the same account | stop reconnecting until the user acts |
| 4008 | policy: too many bad or too-fast messages | reconnect with back-off |
| 4009 | handshake not finished within the allowed time | reconnect with back-off |
| other | network or server trouble | reconnect with back-off (1, 2, 4 … 60 s, with jitter) |

## 2. Identity

- A device makes two key pairs: **signing** (Ed25519, raw 32-byte public key) and **encryption**
  (X25519, raw 32-byte public key). Private keys never leave the device.
- The server gives the account a **user id**: 8 characters from the alphabet
  `23456789ABCDEFGHJKMNPQRSTUVWXYZ` (31 symbols: no `0 O 1 I L`) followed by 1 check character from
  the same alphabet. With `val(c)` the index of `c` in the alphabet, and characters `c1..c8`:

  `check = alphabet[(31 - (Σ i·val(ci) for i = 1..8) mod 31) mod 31]`

  A modulus that is prime with weights 1..8 catches every single wrong character and every swap of two
  neighbours. Ids are written `XXX-XXX-XXX` for people; on the wire they are 9 characters, upper case,
  no dashes. See `vectors/ids.json`.

## 3. Handshake

1. Server → client, as soon as the socket opens:

   ```json
   {"v":1,"t":"hello","nonce":"<32 random bytes>","now":1796700000000,
    "proto":{"min":1,"max":1},
    "app":{"min":"0.1.0","latest":"0.1.0","url":"https://…"}}
   ```

2. Client → server, one of:

   ```json
   {"v":1,"t":"register","id":1,"signPub":"…","encPub":"…","sig":"…"}
   {"v":1,"t":"auth","id":1,"userId":"ABCDEFGHX","sig":"…"}
   ```

   Signed bytes (UTF-8 of the strings joined with `\n`, the values exactly as sent on the wire):

   - register: `hammasir-v1-register`, `nonce`, `signPub`, `encPub`
   - auth: `hammasir-v1-auth`, `nonce`, `userId`

   Replies: `{"t":"ok","re":1,"userId":"…"}`, or `err` with `bad_signature`, `unknown_user`,
   `bad_request`, `register_limit` (too many new accounts from this address today), then close 4002
   (for `register_limit`: 4008). See `vectors/signing.json`.

   `register` is safe to repeat: if an account with the same `signPub` (and the same `encPub`) already
   exists, the server answers with that account's `userId` and does not count a new registration. A
   device whose first answer was lost on the way gets its account back. The same `signPub` with
   another `encPub` is refused with `bad_request`.

3. After a successful `register`/`auth` the server sends the snapshot and from then on pushes:

   ```json
   {"v":1,"t":"state","now":1796700000000,"userId":"…",
    "matches":[{"userId":"…","signPub":"…","encPub":"…","since":1796600000000,
                "online":true,"sharing":false}],
    "incoming":[{"from":"…","at":1796650000000}],
    "blocked":["…"],
    "recipients":1}
   ```

A socket that has not finished the handshake within **30 s** of the next message it sends is closed
with 4009 (the server sets no timers: the check runs when a message arrives; an idle unauthenticated
socket costs nothing and is closed by the host's idle limit). Before the handshake finishes only
`register` and `auth` are accepted.

One account has **one** live socket. A new authenticated socket for the same account closes the older
one with 4003.

## 4. Matching

All are requests (`id`). `user`/`to`/`from` are user ids.

| `t` | Fields | Result | Errors |
|---|---|---|---|
| `req` | `to` | `ok` — **also** when the target does not exist, has blocked the sender, or was already asked. Nothing in the answer tells which. If the target has itself a pending request to the sender, the two are matched at once. | `bad_id`, `self`, `already_matched`, `match_limit`, `rate_limited` |
| `cancel` | `to` | `ok` always | `bad_id` |
| `accept` | `from` | `ok` | `no_request`, `match_limit` (either side is full) |
| `reject` | `from` | `ok` always; the asker is **not** told | `bad_id` |
| `remove` | `user` | `ok` always; takes effect at once | `bad_id` |
| `block` | `user` | `ok`; also removes the match and any pending request in both directions | `bad_id`, `self` |
| `unblock` | `user` | `ok` always | `bad_id` |
| `delete_account` | `confirm` (own user id) | `ok`, then the server closes the socket with 1000 | `bad_request` |

The server never tells a client anything about its **outgoing** requests; the app keeps its own list of
ids it has asked. Reason: any difference in the answer would let someone find out which ids exist or
who blocked them.

Pushes:

| `t` | Fields | When |
|---|---|---|
| `request` | `from`, `at` | someone asked to match with you |
| `request_gone` | `from` | that request was cancelled, or its sender blocked you or deleted the account |
| `matched` | `user` (same shape as in `state.matches`) | a match was made (both sides get it) |
| `unmatched` | `userId` | the other side removed you, blocked you or deleted the account; also sent to the side that did it, as confirmation, after `ok` |
| `presence` | `userId`, `online`, `sharing` | a match connected, disconnected, started or stopped sharing |
| `recipients` | `online` | the number of your matches that are connected changed |

Limits the server enforces itself (it does not trust the app): at most **20** matches per account; at
most **10** `req` per account per hour; at most **5** new accounts per address per day.

## 5. Live location

### Keys (never seen in clear by the server)

- `sid`: 16 random bytes, a new one for every sharing session **and** whenever the set of people
  allowed to see the sharer shrinks (a match was removed or blocked).
- Session key: 32 random bytes, used with **ChaCha20-Poly1305**.
- The session key is delivered to each match separately, sealed with **HPKE** (RFC 9180) base mode,
  suite DHKEM(X25519, HKDF-SHA256) / HKDF-SHA256 / ChaCha20Poly1305, to the match's `encPub`:
  - `info` = UTF-8 `hammasir-v1-session-key`
  - `aad` = UTF-8 `<senderId>|<recipientId>|<sid>` (`sid` as on the wire)
  - `key` on the wire = `enc (32 bytes) ‖ ciphertext (32 + 16 bytes)` = 80 bytes
  - `sig` = Ed25519 signature by the **sender** over UTF-8
    `hammasir-v1-key\n<senderId>\n<recipientId>\n<sid>\n<key>`. HPKE base mode does not say who sealed
    the key; without this signature the relay could hand a recipient a key of its own and then feed it
    invented positions.
- Each position is the UTF-8 JSON
  `{"la":35.689200,"lo":51.389000,"ac":12.0,"sp":3.4,"hd":120.0,"t":1796700000000,"nx":10}`
  (`ac` accuracy in metres, `sp` speed in m/s or null, `hd` heading in degrees or null, `t` the fix
  time on the **sender's** clock (not used for age), `nx` seconds until the sender expects to send the
  next one), sealed with the session key:
  - nonce = 4 zero bytes ‖ `seq` as 8 bytes big-endian
  - `aad` = UTF-8 `<senderId>|<sid>|<seq>`
  - `box` on the wire = ciphertext ‖ 16-byte tag
- `seq` starts at 1 for each `sid` and grows by one. A receiver drops a `loc` whose `seq` is not
  greater than the last one it accepted for that sender and `sid`.

See `vectors/hpke.json` and `vectors/location.json`.

### Messages

| `t` | Direction | Fields | Notes |
|---|---|---|---|
| `share_start` | C→S request | `sid`, `keys`: `{ "<matchId>": {"key":"…","sig":"…"} }` | marks the socket as sharing with this `sid`; a key is forwarded only to ids that are matched **and** connected, as `share_key`; then `presence` (`sharing:true`) to all connected matches. A second `share_start` replaces the `sid` (key rotation). |
| `share_key` | S→C push | `from`, `sid`, `key`, `sig` | |
| `key` | C→S request | `to`, `sid`, `key`, `sig` | a key for one match that connected or was matched later; forwarded only if matched, connected and `sid` is the sender's current one; `ok` either way |
| `key_req` | C→S request | `from` | "I get `loc` from this match but have no key"; forwarded to that match as push `key_req` `{ "from": "<asker>" }` only if matched and connected; `ok` either way |
| `loc` | C→S, no `id` | `sid`, `seq`, `box` | forwarded as `loc` `{ "from", "sid", "seq", "box", "at" }` to every connected match, `at` = server time of arrival. Refused (`err` without `re`): `not_sharing` (no `share_start`, or another `sid`), `rate` (less than **3 s** after the last accepted one; a tolerance of 500 ms is allowed for network bunching), `too_large` (`box` longer than **1024** characters) |
| `share_stop` | C→S request | — | clears the sharing mark; `presence` (`sharing:false`) to all connected matches |

Rules the server enforces:

1. A `loc` or a key reaches **only** accounts that are in the `matches` table with the sender at the
   moment it arrives. This is decided on the server for every message; removing a match takes effect
   for the very next message.
2. Positions are forwarded and forgotten. Nothing about a `loc` (not the box, not the time) is written
   to storage or kept in memory after the forward. The only per-socket state is: user id, handshake
   nonce and time, sharing flag, current `sid`, time of the last accepted `loc`.
3. When a socket closes, its matches get `presence` with `online:false, sharing:false`.

### What a receiver shows

- `presence.sharing` turned false while the match stays online → the marker is removed at once.
- The match went offline → the last position stays, greyed, with its age.
- No `loc` for longer than `max(60 s, nx + 30 s)` while sharing → greyed with its age ("stale"). Age is
  always computed from `at` (server clock) and the client's measured offset to the server clock, never
  from the sender's `t`.

## 6. What the server stores

```
users(id PRIMARY KEY, sign_pub, enc_pub, created_at, last_seen_at)
match_requests(from_id, to_id, created_at, PRIMARY KEY(from_id, to_id))
matches(a_id, b_id, created_at, PRIMARY KEY(a_id, b_id))      -- a_id < b_id
blocks(owner_id, blocked_id, created_at, PRIMARY KEY(owner_id, blocked_id))
rate(bucket PRIMARY KEY, count, window_start)                  -- request and register limits
meta(key PRIMARY KEY, value)                                   -- schema_version
```

It does **not** store: names, nicknames, phone numbers, e-mail, positions, session keys, movement
history. It does know: which ids are matched, who is connected when, and the network address of each
connection (used only for the register limit, kept as a salted hash in `rate.bucket`).

Schema changes are additive only (a rollback of the server must still read the newer schema).

## 7. Safety code

Both sides of a match can compare a short code to detect a relay that swapped public keys. With the two
records `userId ‖ "\n" ‖ signPub ‖ "\n" ‖ encPub` (wire strings) sorted by `userId` and joined by
`"\n"`: `SHA-256` of the UTF-8 bytes, first 5 bytes as an unsigned big-endian integer, modulo `10^12`,
printed as 12 decimal digits in groups of four. See `vectors/safety_code.json`.
