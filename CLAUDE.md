# Hammasir — working agreement

Read this before changing anything. It is short on purpose; details are in `docs/`.

Hammasir (working name) shows a map, finds places, routes, and lets people who accepted each other see each other's live position while they choose to share it. One code base builds it for every system Flutter builds for: Android, the browser, Linux, Windows, macOS and iOS (decision 0001). A change that works on one of them and breaks another is not done.

## The promise

1. A user's position is visible only while they turned sharing on, and only to people they accepted. Turning sharing off or removing a person takes effect at once.
2. A position shown on the map is fresh, or it is clearly marked as old.

Every change is judged against these two sentences first. The tests that hold them are `packages/lm_app/test/core_promise_test.dart` and `server/test/core_promise.test.ts`. A change that touches sharing, matching or the protocol must keep them passing, and a new promise test must be shown to fail when the rule it guards is removed.

## Layout

| Path | What | Depends on |
|---|---|---|
| `protocol/` | The wire protocol and reference vectors. Source of truth for client and server. | — |
| `packages/lm_core` | Pure Dart rules: geometry, ids, frames, encryption, sending, freshness, route progress, Persian and Arabic text. | nothing with I/O |
| `packages/lm_app` | Engines (one writer each), platform interfaces + fakes, screens, texts. No plugin. | `lm_core` |
| `app` | The runner: plugins behind the interfaces, `main.dart`, platform folders. | both |
| `server` | The relay: protocol core, Cloudflare host, Node development host. | `protocol/` |
| `tools/check_rules.sh` | The rules below that a compiler cannot check. | — |
| `docs/` | Progress, decisions, capabilities, walkthrough (with the unhappy paths), licences. | — |

## Rules

- **The closed list of network uses.** The app talks to: the map tiles and style (`tiles.openfreemap.org`), place search (`photon.komoot.io`, `nominatim.openstreetmap.org`), the relay (address from settings or `HAMMASIR_RELAY_URL`), a routing server (address from settings or `HAMMASIR_ROUTING_URL`), and it opens `www.openstreetmap.org` and `openfreemap.org` in the browser when the user taps the copyright notice. Nothing else: no analytics, no crash reporting, no fonts or scripts from a CDN. A new use needs the owner's decision and a decision record. `tools/check_rules.sh` holds the list.
- **No position on the server, ever.** Not stored, not logged, not "for a moment while debugging".
- **No background position access.** Only "while in use", plus the visible foreground service on Android. The icon and the notification are never hidden.
- **Time and randomness are injected.** `DateTime.now()` lives in `platform/clock.dart` only; random generators are made in `app/lib/platform/device_services.dart` only.
- **One writer per state.** An engine owns its `ValueNotifier`; screens read and call methods. No logic in widgets.
- **Capabilities, not platforms.** Screens ask `PlatformCapabilities` and `LocationAccess`, never "which system is this".
- **Texts** live in `packages/lm_app/lib/l10n/*.arb`: Persian (the template, written first), Arabic and English (decision 0010). A new sentence goes into all three. Persian uses Persian digits and letter forms; Arabic uses Latin digits and Arabic letter forms. No sentence in a widget. (Two exceptions, each in all three languages: the start-up failure page in `app/lib/main.dart`, shown when the texts cannot be loaded, and the system's permission sentence in the iOS and macOS `Info.plist`.)
- **Reference data is not edited to make a test pass.** `protocol/vectors/*`, `packages/lm_core/test/data/*`. If a vector is wrong, say why in the change that fixes it.
- **No secret in the repository or in the app.** No keys, no signing files, no tokens.
- **Upgrades are changes of their own.** A dependency, the Flutter version, the vendored map engine or a GitHub action is never upgraded together with other work.
- **No library that needs a paid licence** for release builds; no public demonstration routing server in a published app; the OpenStreetMap tile servers are not used.

## Only the owner

The agent prepares these and stops: creating an account on any service; creating or handling the signing key; choosing the final name and application id; any public release; deploying the relay (`wrangler login`, `wrangler deploy`); deleting data on a real server; spending money.

## Before saying "done"

```
(cd packages/lm_app && flutter gen-l10n)   # after any change to an .arb file; tests read the generated code
bash tools/check_rules.sh
dart format --output=none --set-exit-if-changed app/lib app/test packages   # not ".": build folders break it on Windows
flutter analyze --fatal-infos
(cd packages/lm_core && dart test && dart test -p chrome)
(cd packages/lm_app && flutter test)
(cd app && flutter test)
(cd server && npm test)
# with the relay running (see below): the engines against the real server
(cd app && HAMMASIR_E2E_RELAY=ws://127.0.0.1:8787/v1/ws flutter test test/relay_e2e_test.dart)
```

Then update `docs/PROGRESS.md` (what is verified by tests, what was seen running, what was not checked) and `CHANGELOG.md` if a user can see the change. Report in those same three columns. "Compiled" is not "works".

## Running it locally

```
(cd server && npm install && npm run dev:node)        # relay on ws://127.0.0.1:8787/v1/ws
(cd app && flutter run -d chrome --dart-define=HAMMASIR_RELAY_URL=ws://127.0.0.1:8787/v1/ws)
```

Two browser profiles (or one normal and one private window) give two accounts. The language is chosen on the first page.
