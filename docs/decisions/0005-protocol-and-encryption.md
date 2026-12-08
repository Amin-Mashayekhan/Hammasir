# 0005 — One written protocol, an untrusted relay, encryption in pure Dart

Status: accepted, 2026-12-08.

## Situation

Positions travel through a server the owner runs for free. The promise must hold even if that server is wrong, curious or taken over, and the client and server are written in different languages.

## Decision

- `protocol/PROTOCOL.md` is the single source of truth. The Dart client and the TypeScript server are both written from it. `protocol/vectors/*.json` hold reference values (ids, signatures, HPKE, location frames, safety code) that tests on both sides must reproduce. Vectors are never edited to make a test pass.
- An account is two key pairs made on the device (Ed25519 to sign, X25519 to receive keys) and a short id the relay gives out. There is no password, e-mail or phone number.
- A sharing session has a fresh symmetric key. The sender seals it to each accepted match with HPKE (RFC 9180: X25519, HKDF-SHA256, ChaCha20-Poly1305) and signs it. Each position is encrypted with ChaCha20-Poly1305 under that key with its sequence number as nonce. When someone leaves the audience a new session key is made.
- A receiver shows a position only if it comes from a current match, under a session key signed by that match, with a sequence number higher than the last one.
- Two people can compare a short safety code to see that the relay did not swap keys.
- All of it is pure Dart (`package:cryptography`), so the same code runs on every platform including the browser.

## Consequences

- The relay never sees a position, a session key or a nickname, and stores nothing about where anyone is. It does see who is matched with whom, who is online and when frames flow.
- A relay that lies can withhold or delay frames; the receiver then shows the position as old, then as offline. It cannot make up a position, replay an old one or add a listener (tests in the "dishonest relay" group).
- Pure-Dart encryption is slower than native code. One position every 5 to 60 seconds for at most 20 receivers is far below where that matters.
- There is no forward secrecy beyond one sharing session, and no protection of who talks to whom.
- A lost device cannot be recovered: its keys are gone, and the account with them.

## Not checked

The encryption design was written and tested by the agent that built it. It has not been reviewed by a person who does this for a living, and it should be before the app is given to people who depend on it.
