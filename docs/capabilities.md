# What each platform can do

The screens ask about capabilities (`PlatformCapabilities`, `LocationAccess`), never about the name of the platform. This table is the reason behind each answer. "Seen" means a person or the agent looked at it running; everything else is compiled or only written.

| | Android | Web | Linux | Windows | macOS | iOS |
|---|---|---|---|---|---|---|
| Map, search, people, receiving positions | yes | yes | yes | yes | yes | yes |
| What the map engine needs | OpenGL ES 3.0, Android 7 | WebGL 2 | a Vulkan 1.1 driver | a Vulkan 1.1 driver | Metal, macOS 14.3 | Metal, iOS 15 |
| Own position | fused provider | browser | GeoClue | Windows location service; looked at only after the user asks in that run, because the plugin cannot look without asking | Core Location | Core Location |
| Sharing while the app is in front | yes | yes | yes | yes | yes | yes |
| Sharing with the screen off or the app behind | yes: foreground service, notification, wake lock | no: the browser slows or stops hidden tabs | not set up | not set up | not set up | no: background updates are off |
| `sharesWithScreenOff` | true | false | false | false | false | false |
| Account keys | Keystore-backed storage | site storage (no system key store) | secret service (needs a keyring) | a file in the user's application data, protected by Windows for that user (DPAPI) | Keychain | Keychain |
| `keysInSystemKeyStore` | true | false | true | true | true | true |
| Own `User-Agent` on search and routing | yes | no: browsers forbid it | yes | yes | yes | yes |
| Battery level for the slower pace | yes (the app's own channel to the activity) | no | no | no | no | no |
| Documents (settings, people) | files | `localStorage` | files | files | files | files |
| Backups of app data | off | — | — | — | — | not decided |

## How far each platform was checked (2026-12-08)

| | Compiled | Seen running | On a real device |
|---|---|---|---|
| Web | yes, on the developer machine | yes, in a desktop browser | no phone browser |
| Windows | yes, debug build on the developer machine | yes, on the developer machine, against the development relay: first run; the first-run choice kept after a restart; an account made and its id shown on the people page (WebSocket and key store work); the home screen with its sharing bar and credit line. The map itself could not be drawn there (no Vulkan driver); the notice that says so was seen | that machine only |
| Android | no: the build stopped at fetching the Android build tools (see below) | no | no |
| Linux | no | no | no |
| macOS | no | no | no |
| iOS | no | no | no |

Linux, macOS and iOS can be compiled only by the CI workflow (`.github/workflows/ci.yml`), which has not run yet: nothing has been pushed.

Windows, what the plugins do (read in their source, not seen running):

- Keys: `flutter_secure_storage_windows` 4.2.2 keeps them in one file, `flutter_secure_storage.dat`, under the user's application data, encrypted with DPAPI for the Windows user. It writes that file in place, not through a temporary file. If the file cannot be decrypted or read (a write cut off by a crash, or an administrator resetting the user's password), the plugin deletes it and reports an error: that start ends on the start-up failure page, and the next start makes a new account, so the accepted people are gone. The same loss happens on every platform when its key store forgets the keys; on Windows the causes above make it likelier.
- Position: `geolocator_windows` 0.3.0 answers "may I look?" by asking (Windows 11 24H2 and later show a question to desktop apps), gives the time of a position in seconds where milliseconds are expected, sends 0 for an unknown heading or speed, and reads a position every second whatever pace is asked. The runner corrects the first three (`GeolocatorLocationSource`, tested in `app/test/geolocator_location_source_test.dart`); the pace of sending is the app's own and does not depend on it.

Windows: the developer machine is a 2015 laptop (Intel HD 5500 and AMD R9 M375, drivers of that year) without a Vulkan driver, so the map engine cannot start there; see decision 0003. The first build took about 17 minutes, most of it the native map engine. Position access on Windows (the system's location service, switched in Settings → Privacy → Location) was not tried.

Android: on 2026-12-08 Google's package server (`dl.google.com`) answered 404 to every request from the developer machine, so Gradle could not fetch the build-tools version that the `geolocator_android` plugin names. An early version of the app that only showed the map did compile to an APK that morning. The Kotlin in `MainActivity.kt` (battery level, notification permission) has therefore never been compiled. The first CI run, or a build on a machine that reaches that server, settles it.

## Android permissions

Declared in `app/android/app/src/main/AndroidManifest.xml`, each with its reason: `INTERNET`, `ACCESS_COARSE_LOCATION`, `ACCESS_FINE_LOCATION`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_LOCATION`, `POST_NOTIFICATIONS`, `WAKE_LOCK`. CI reads the merged manifest after the Android build and fails if a plugin has added the permission to read positions in the background.

## Before a platform is called supported

1. It is compiled by CI.
2. The walkthrough in `docs/walkthrough.md` is done on a real device and its date is written into the table above.
3. For sharing: the device is left with the screen off for 30 minutes while a second device watches, and the ages shown are written down.
