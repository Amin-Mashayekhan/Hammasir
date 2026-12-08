# 0007 — Position access only "while in use"; a visible notification on Android

Status: accepted, 2026-12-08.

## Situation

The app must never read a position without the user seeing that it does. Each platform has different rules for reading positions when the app is not in front.

## Decision

- The app asks only for access "while the app is in use", on every platform. The Android permission for background access is never declared (`tools/check_rules.sh` rule 5, and a CI step that reads the merged manifest).
- Android: while sharing is on, positions are read by a foreground service of type "location" with a notification that cannot be swiped away, and a wake lock so that positions are also sent with the screen off. The notification permission is asked for when sharing is turned on, through a few lines in the app's own Android activity instead of a permission plugin. If the user refuses it, sharing still works and the system lists the app among the active apps.
- iOS and macOS: positions are read only while the app is open and in front. Background updates are off and no background mode is declared.
- Web: the browser's own permission and its own indicator; a tab in the background may be slowed or stopped by the browser.
- Linux: GeoClue through `geolocator_linux`.
- Windows: the system's location service through `geolocator_windows`, while the app is open. Access is decided in Windows' privacy settings, and newer versions of Windows also ask the user. Because the plugin's "may I look?" is itself that question, the runner does not look until the user has asked during that run (pressed the position button or turned sharing on); each run starts with the own position off.
- The sensor is read only while something needs it (`LocationHub` leases): the map being open, navigation, or sharing. With no lease the subscription is closed.
- The library `flutter_background_geolocation` is not used: its release builds need a paid licence.

## Consequences

- On iOS, macOS and the web, sharing stops being fresh when the app leaves the front (on Linux and Windows: when the window is closed or the machine sleeps; a window behind other windows was not tried); watchers see the position turn old (0006). The explanation shown before sharing is first turned on says so on these platforms (`PlatformCapabilities.sharesWithScreenOff`).
- On Android the wake lock costs battery for as long as sharing is on.
- Makers of Android phones add their own power saving that can stop a foreground service. The app cannot prevent that; it can only show the truth to watchers.
- Turning on background reading on iOS later is a new decision: it needs a background mode, the blue indicator, and a review by Apple.

## Not checked

None of this has run on a real device, and the Android side has not even been compiled (see `docs/capabilities.md`). The foreground service, the notification, the wake lock and what happens when the app is swiped away are written from the plugin's documentation. GeoClue on Linux was not tried. In the browser, the refusal path was seen: with access refused, sharing stays off and the app says why.
