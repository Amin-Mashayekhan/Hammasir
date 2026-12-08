# 0004 — Small JSON documents and a key vault instead of a database

Status: accepted, 2026-12-08. Differs from the plan, which named SQLite on the device.

## Situation

The device stores three things: the account keys, the settings, and the list of people with the nicknames the user gave them. All are small (20 matches at most) and each is read whole at start and written whole on change. Positions of other people are never stored.

## Decision

- Keys go to the system's place for secrets through `KeyVault` (Android Keystore, Apple Keychain, Linux secret service, on Windows a file protected by Windows for the user (DPAPI); in the browser, site storage).
- Everything else is one JSON document per subject through `JsonStore`: a file in the app's private folder on devices, a `localStorage` entry in the browser. Each document carries a version field `v`.
- Files are written to a temporary file and renamed over the old one; writes to one document are run one after another; a file that cannot be parsed is renamed to `*.unreadable` and the document opens as missing.
- Android backups are switched off for the whole app, so keys and the list of matches do not leave the device.

## Consequences

- No native database library on six platforms, no schema migrations, and the same storage code path in the browser.
- A document is rewritten whole on every change. Fine for kilobytes; wrong for anything that grows. A feature that stores many records (for example saved places or offline packs) needs its own store and its own decision.
- A change of a document's shape is handled where it is read, by its `v` field. There is no migration yet because there is only version 1.
- With backups off, a user who changes phone starts with a new account and asks their matches again. That follows from "keys never leave the device" and is said on the first-run page.
- In the browser the keys are only as safe as the site's storage: any script running on the page's origin can read them. The app says so on that platform.

## Not checked

The secret service on Linux needs a running keyring; what the app shows when there is none was not tried. Keychain access on macOS needs a signed build and was not tried.
