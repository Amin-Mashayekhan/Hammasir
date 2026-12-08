# Progress

State on 2026-12-08. Version 0.1.0, not released. Nothing is committed to git yet, nothing is pushed, nothing is deployed.

"Tests" means automated tests that pass on the developer machine. "Seen" means someone looked at it running. A blank means not checked. "Compiled" is never counted as "works".

## What is checked, and how

| Part | Tests | Seen running | On a real device |
|---|---|---|---|
| Rules: geometry, ids, protocol frames, sending pace, freshness, route progress, Persian and Arabic text (`lm_core`) | 270 on the Dart VM, 94 in Chrome (the Persian and Arabic tables read files, so they run on the VM only) | — | — |
| Encryption: signatures, HPKE, position boxes, safety code, against reference vectors | part of the above; the same vectors pass in the server's tests | — | — |
| The promise on the client: 20 tests with simulated devices and an in-memory relay under fake time, including a relay that lies | yes; three rules were removed on purpose and the tests failed each time | — | — |
| Relay client, identity, people, search, routing, settings, position hub | 64 tests | — | — |
| Screens: first run, map, sharing bar, people, search, route, navigation, settings; Persian, Arabic and English, each on a small phone with text at twice its size and in a desktop window; the map that cannot be drawn; the three text files (same keys and placeholders, the right digits and letter forms, every Arabic count with its six forms) | 59 tests | web: first run, map, people, request, accept, safety code, refused position access, removal; in Arabic the settings page, the search bar and the sharing bar. Windows: first run, home screen, people page, the "cannot draw the map" notice | no |
| Runner: file store; the map-start watch; Windows position corrections and the "do not ask on its own" rule | 21 tests (and the end-to-end test below) | — | — |
| Runner: position, WebSocket, key store, map surface, links | — | web: all but a real position. Windows: WebSocket and key store (an account was made); the map surface failing to start | no |
| Client engines against the real relay code over a real WebSocket: register, match, share, stop, share again, remove, delete account | 1 test, with a simulated sensor | — | — |
| Relay server | 97 in Node, 2 inside the Workers runtime; the deploy bundle builds with `--dry-run` | Node development host, used by the checks above | never deployed |
| Repository rules (`tools/check_rules.sh`) | 9 rules; five were broken on purpose and each was reported | — | — |

## Platforms

| | Compiled | Seen | Real device |
|---|---|---|---|
| Web | yes | yes, desktop browser | no |
| Windows | yes, debug build | yes, on the developer machine, but without a map: its graphics have no Vulkan driver | that machine only |
| Android | **no** — see below | no | no |
| Linux | no | no | no |
| macOS | no | no | no |
| iOS | no | no | no |

- **Windows** was added after the owner said that "OS" meant every system Flutter builds for (decision 0001). The map engine on Windows and Linux needs a Vulkan 1.1 driver; the developer laptop (Intel HD 5500, AMD R9 M375, 2015 drivers) has none, so the map could not start there. The app now says so above the empty map instead of showing nothing (decision 0003). A map drawn on Windows, and position access on Windows, have not been seen.
- **Android.** The build of the finished app stopped because Google's package server answered 404 from the developer machine all afternoon; the build tools one plugin names could not be fetched. An early map-only version built that morning. `MainActivity.kt` (battery level, notification permission) and the manifest have never been compiled or run.
- **Linux, macOS, iOS.** Only CI can compile them, and CI has never run.
- **CI** (`.github/workflows/ci.yml`, now with `build-windows`, and `libepoxy-dev` added to the Linux job as the map package asks) is written and has never run. Expect its first run to need fixes.

## Not seen anywhere

- A real position travelling from one device to another and drawn as a marker. The browser used for checking refuses position access; the path is covered by tests with a simulated sensor only.
- A map drawn by the native engine (Windows, Linux, Android, macOS, iOS).
- Sharing with the screen off, the Android notification, the wake lock, battery use.
- Routing against a real Valhalla server. The public demonstration server could not be reached; the parser is tested against hand-written answers.
- Search against the real Photon and Nominatim services.
- The app with no network, on a slow network (the map was once blank for about 20 seconds with no sign of loading), or after days of running.
- The relay on Cloudflare: hibernation, limits, cost.

## Known gaps

- Offline map packs, routing without a server, spoken directions: in the plan, not built.
- When the relay refuses a new account because too many were made from one address that day, the app shows the general "cannot reach the relay" banner and keeps trying. It should say the reason.
- No sign that map tiles are still loading.
- On Windows and Linux computers without a Vulkan driver there is no map at all (the rest works). A second renderer for them would be a new decision.
- On Windows each run starts with the own position off until the user presses the position button or turns sharing on, because the position plugin cannot look without asking. Reading Windows' answer without asking would need a few lines of C++ in the runner (`DeviceAccessInformation`); not done.
- On Windows the key-store plugin deletes a key file it cannot read, and the next start makes a new account (`docs/capabilities.md`). Keeping a copy, or telling the user, is not done.
- The battery-saving pace works on Android only.
- The system's permission text on iOS and macOS is one string in three languages, not localised per language (that needs the Xcode project, which only a Mac can check).
- No native Arabic speaker has read the Arabic texts or the guidance table (`packages/lm_core/test/data/guidance_ar.json`). The Persian table is also still waiting for the owner's reading.
- Arabic shows Latin digits (decision 0010). Readers who expect Arabic-Indic digits would notice.
- The encryption design has not been reviewed by a specialist (decision 0005).
- No licence file for the app's own code.

## Waiting for the owner

1. **Name and application id.** "Hammasir", `dev.hammasir.hammasir` and the Windows company field `dev.hammasir` are working values. They are hard to change after a release.
2. **A first commit and a push**, so that CI runs. Nothing was committed because that was not asked for.
3. **An Android build** on a network that reaches `dl.google.com`, then the walkthrough on a phone.
4. **A Windows computer with a Vulkan driver** (most graphics cards and drivers from 2017 on) to see the map drawn on Windows.
5. **The relay.** Creating the Cloudflare account, `wrangler login` and `wrangler deploy` are the owner's. Then the address goes into the app with `--dart-define=HAMMASIR_RELAY_URL=wss://…`.
6. **A routing server**, or the decision to ship without routing.
7. **The signing key** and any release.
8. **The plan's spikes S1–S7** (real-device behaviour, cost measurement); none was done.

## For the next reviewer

Where to look first, because these parts carry the most risk or were checked least:

1. **The promise.** `packages/lm_app/test/core_promise_test.dart` and `server/test/core_promise.test.ts`, then the code they hold: `packages/lm_app/lib/src/share/`, `packages/lm_app/lib/src/realtime/relay_client.dart`, `server/src/core/`.
2. **Encryption** against `protocol/vectors/`: `packages/lm_core/lib/src/crypto/`. Never reviewed by a specialist.
3. **The runner**, which no automated test drives on a device: `app/lib/platform/*.dart`, `app/lib/map/maplibre_surface.dart` (including the `FlutterError.onError` watch that turns a failed map start into a notice), `app/android/app/src/main/kotlin/**/MainActivity.kt` (never compiled).
4. **Arabic** (the latest round): `packages/lm_core/lib/src/text/ar_text.dart` against `test/data/guidance_ar.json`, `packages/lm_app/lib/l10n/app_ar.arb`, `Fmt` in `packages/lm_app/lib/src/ui/format.dart`, decision 0010. A native reader is the missing check.
5. **The Windows addition**: `app/windows/` is Flutter's template with the window title and product name changed; CI job `build-windows`; decisions 0001, 0003, 0007; `docs/capabilities.md`.
6. **Screens read only through their tests**: people, search, route and settings (`packages/lm_app/lib/src/ui/`).

How this round was checked: the commands in `CLAUDE.md` ("Before saying done"), all passing, plus the Windows build and run described above. A second agent reviewed the Windows and map-failure changes without being told the conclusions; what it found and what was done about it is in the last section.

## How this was built

One agent wrote the core, the engines, the runner, the tests and these documents. Two helper agents wrote the relay server and the screens to a written protocol and written interfaces; the first agent ran all of their tests and read the parts that carry the promise in full (the relay's protocol core and hosts; the app shell, the home screen and the sharing bar). The people, search, route and settings screens were checked through their tests and in the browser, not read line by line. The screens agent was stopped before it finished its last test file; that file was completed and now passes. A third helper agent reviewed the Windows round; a fourth (a different model) reviewed the Arabic wording.

## Review of the Windows round

A second agent read the changes of this round without being told the conclusions, and checked its claims in the plugins' source. What it found, and what was done:

| Finding | Done |
|---|---|
| The first version of the map-start watch replaced `FlutterError.onError` per map and put it back on close; two maps replacing each other in one frame left a closed map in the handler chain for good. | Rewritten as `app/lib/map/map_start_watch.dart`: one handler put in front once per run and never taken out; maps join and leave a set. Writing its tests exposed one more flaw in an intermediate version (a stale "installed" flag after someone else replaced the handler), which the install-once design removes. 8 tests; removing the forward to the earlier handler, or the "tell once" rule, makes them fail (tried). |
| The screen callback ran before the report went on, so a throwing screen would have swallowed the report. | The report goes on first; a throwing screen is reported on its own. Tested. |
| The "cannot draw" notice could be replaced by a later "not loaded" when both waited for the same frame. | The rule is asked again when the change is made. |
| On Windows the position plugin's "may I look?" is itself the system's question, so opening the home screen could ask. | The runner does not look on Windows until the user asks in that run. Tested with the platform set to Windows; removing the rule makes the test fail (tried). |
| Windows positions carry their time in seconds, and 0 for an unknown heading and speed. | Corrected in the runner and tested with the exact map the plugin sends; removing the time correction makes the test fail (tried). |
| The docs said the Windows keys are kept with Credential Manager; the plugin version in use keeps a DPAPI-protected file, deletes it when unreadable, and writes it in place. | Docs corrected; the risk is listed under "Known gaps". Not changed in code. |
| The two new sentences promised that search and people still work, though both show their results on the map. | Reworded: sharing and the people list still work. |
| The map package's "could not create the map" label is copied by hand into a test, so a change in the package would not be noticed. | Not solved; decision 0003 says to check it at every upgrade of the package. |
| A virus scanner holding a settings file open could make a write fail on Windows. | Not changed; plausible, not seen. |
| Found afterwards by looking at the running Windows app: the reworded sentences were in the `.arb` files but the generated text code was not regenerated, and the screen tests compare against that same generated code, so they stayed green. | Regenerated. CI now regenerates the texts and fails if the result differs from what is committed; `CLAUDE.md` lists the step. |

## Arabic, the third language

The owner asked for English, Arabic and Persian. Arabic was added as the third language (decision 0010):

- 196 screen texts in `app_ar.arb`, with all six Arabic plural forms where a number is counted.
- `ArText` in the core for distances, durations, "ago" and turn instructions. It is specified by a hand-written table of 139 cases (76 sentences, 21 distances, 23 durations, 19 ages), written before the code. Removing the Arabic number agreement on purpose made two tests fail.
- The picker on the first page and in settings, the start-up failure page and the iOS/macOS permission sentence.
- A first run opens in the device's language when the app has it, otherwise in Persian; once a language is stored, it stays. The device's languages are a new entry of `PlatformServices` (`deviceLanguages`), read once at start. Tested with a simulated device set to German, Arabic and English (it opens in Arabic, and stays Arabic after the device is switched to English) and one set to German and Turkish (Persian). Making the settings ignore the device made the test fail (tried). The runner's part, reading the system's list of languages, has not been seen on a device.
- Tests for storing the choice, right-to-left direction, search language, and the wording of each language. The layout tests now walk every screen in all three languages. In Arabic with large text on a small phone, they found that the settings page's connection-test button was not yet built when the walk tried to tap it. The page was not broken; the walk now scrolls to the button first, as it already did for the routing button.

A second agent, on a different model (Sonnet), read the Arabic without being told what to expect. It found:

| Finding | Done |
|---|---|
| The sentence about pressing Stop was ungrammatical (متى with a past verb) and did not say what stops. | Rewritten: عند الضغط على «إيقاف» تتوقف المشاركة … |
| The first-page sentence read as one pair accepting each other, and added "by himself". | Rewritten: قبِل بعضُهم بعضًا. |
| "تابع مباشرة" can read as "go on immediately" rather than "straight ahead". | Changed to "تابع للأمام" in the reference table first, then in the code. The table's note says why. |
| Eight style points: a stiff "حتى و", an unclear "يراها", a singular "add companion", a missing unit after the minimum length, permission wording, two calques of "give a position", "round trip", and the feature name in the permission sentence. | All taken. |

What it confirmed without change: the plural forms, number agreement in the table (1, 2, 3–10, 11–99, 100–111), the genitive after منذ, consistent terms, and no Persian letters or other digits.
