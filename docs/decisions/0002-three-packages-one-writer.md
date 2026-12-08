# 0002 — Three packages; state in plain engines with one writer each

Status: accepted, 2026-12-08.

## Situation

The app's promise (a position is seen only while sharing is on and only by accepted people) is a rule about time, order and failure. Such rules are only trustworthy when tests can run them without a device, a network or a real clock.

## Decision

- `packages/lm_core` — pure Dart. Geometry, ids, protocol frames, encryption, sending rules, freshness, route progress, Persian and Arabic text. No Flutter, no files, no network, no clock.
- `packages/lm_app` — Flutter, but no plugin. The engines (relay client, identity, people, sharing, peers, location hub, search, routing, settings), the platform interfaces with in-memory fakes, and the screens. Its tests run on any machine.
- `app` — the runner. The only package with plugins: it implements the interfaces of `lm_app` and starts the app.

Each piece of state has exactly one writer: an engine class that exposes a `ValueListenable`. `AppCore` wires the engines together. Riverpod is used only in the screens, as a thin way to listen. Time comes from an injected `Clock`, randomness from an injected function; `tools/check_rules.sh` fails the build when either is read anywhere else.

## Consequences

- The promise is tested with several simulated devices and an in-memory relay under fake time (`packages/lm_app/test/core_promise_test.dart`), in seconds.
- A new platform is a new set of implementations in `app/lib/platform`, not a change to the rules.
- More files and one more layer than a single-package app. Screens cannot call a plugin directly even when that would be shorter.
- The engines do not depend on Riverpod; replacing the state library touches only `lib/src/ui`.

## Not checked

The plugin implementations in `app/lib/platform` have tests only where they hold logic of their own (the file store). The rest is glue that is checked by running the app.
