# Hammasir

A map with place search and routing, where people who accepted each other can see each other's live position while they choose to share it. "Hammasir" is a working name.

The promise the whole project is built around:

1. A user's position is visible only while they turned sharing on, and only to people they accepted. Stopping or removing someone takes effect at once.
2. A position on the map is fresh, or clearly marked as old.

Positions are encrypted on the device for the accepted people. The relay server passes them on and can neither read nor store them.

One Flutter code base builds the app for Android, the browser, Linux, Windows, macOS and iOS. How far each of them has been checked is in `docs/PROGRESS.md`; most have not run on a real device yet.

The app speaks Persian (the default), Arabic and English (decision 0010).

## Where things are

- `CLAUDE.md` — the rules for working in this repository. Read first.
- `docs/PROGRESS.md` — what works, how it was checked, what is not done, what waits for the owner.
- `docs/decisions/` — why things are the way they are.
- `docs/capabilities.md` — what each platform can do.
- `docs/walkthrough.md` — how to check a build by hand, and every unhappy path.
- `docs/licences.md` — licences and the terms of the services used.
- `protocol/PROTOCOL.md` — what travels between app and relay.

## Try it

Needs Flutter 3.47.9 and Node 22.

```
cd server && npm install && npm run dev:node
```

```
cd app && flutter run -d chrome --dart-define=HAMMASIR_RELAY_URL=ws://127.0.0.1:8787/v1/ws
```

Open the app a second time in a private window to get a second account. On a desktop, `-d windows`, `-d linux` or `-d macos` in place of `-d chrome` runs the same app in its own window.

## Check it

```
bash tools/check_rules.sh
flutter analyze --fatal-infos
(cd packages/lm_core && dart test)
(cd packages/lm_app && flutter test)
(cd app && flutter test)
(cd server && npm test)
```
