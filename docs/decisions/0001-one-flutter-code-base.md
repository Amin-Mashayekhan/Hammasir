# 0001 — One Flutter code base for every system Flutter builds for

Status: accepted, 2026-12-08; widened the same day (see "History"). Replaces decisions D1 and D2 of the plan (`Plan live map matching/app2-map-live-match-plan.md`: Kotlin with Compose, Android only).

## Situation

The plan chose a native Android app. The owner then asked for the app "in Flutter in android, web, linux, OS", and later said what "OS" stands for: the operating systems that Flutter can build for.

## Decision

One Flutter workspace builds the app for all six: Android, the browser, Linux, Windows, macOS and iOS. Each has its runner folder under `app/` and its build job in CI.

## Consequences

- Rules, protocol, encryption and screens are written once and tested once.
- What the plan decided for Android alone had to be decided again for each platform; see 0007 for position access and `docs/capabilities.md` for what each platform can do.
- The plan's reasons for Kotlin (direct control of the foreground service) are answered with a plugin on Android. How the service behaves on real phones of different makers is not known.
- Only Android shares with the screen off. On the other five the app must stay in front, and the browser has no key store. The screens say so where it matters.
- Every plugin must exist for six systems, or sit behind an interface with an honest "not here" answer (battery level is the example). A plugin that covers fewer systems is a reason to look for another way before it is a reason to drop a system.
- Six builds to keep green. A platform is called supported only after the steps at the end of `docs/capabilities.md`.

## History

- 2026-12-08, first form: five platforms. "OS" had been read as Apple's systems, and Windows was left out although the developer machine runs it.
- 2026-12-08, after the owner's answer: Windows added (`app/windows`, CI job `build-windows`). No code outside the runner folder changed: the position, key store, link and map plugins already had Windows parts, and the capability answers for Windows are the desktop ones.

## Not checked

See the table in `docs/capabilities.md`, which is kept current. In short: the browser and Windows builds were made and looked at on the developer machine; Android did not build there (Google's package server was out of reach); Linux, macOS and iOS can only be compiled by CI, which has never run. Nothing has run on a phone.
