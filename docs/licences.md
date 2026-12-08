# Licences and terms

What the app is built from and what it uses while running. Checked on 2026-12-08 from each package's own licence file. Flutter collects the licence texts of all Dart packages into the app at build time; the "About" section in settings names the data sources.

## Code shipped in the app

| What | Licence | Note |
|---|---|---|
| Flutter, Dart and their own packages (`http`, `web`, `intl`, `meta`, `path_provider`, `url_launcher`, `web_socket_channel`) | BSD-3-Clause | |
| `maplibre` and its platform packages | BSD-3-Clause | downloads its prebuilt native engine at build time |
| MapLibre Native C library (prebuilt by `maplibre_native_ffi`, shipped inside the Android, Windows, Linux, macOS and iOS builds) | BSD-2-Clause | |
| MapLibre GL JS 6.21.0 (`app/web/vendor/maplibre-gl`) | BSD-3-Clause | shipped with the web build |
| PMTiles 4.5.0 (`app/web/vendor/pmtiles`) | BSD-3-Clause | shipped with the web build |
| `geolocator`, `geolocator_linux`, `geolocator_windows` | MIT | |
| `flutter_secure_storage` and its platform packages (`flutter_secure_storage_windows` among them) | BSD-3-Clause | |
| `flutter_riverpod` | MIT | |
| `cryptography` | Apache-2.0 | |
| `geobase` (through `maplibre`) | BSD-3-Clause | |
| Vazirmatn font (`packages/lm_app/assets/fonts`) | SIL Open Font License 1.1 | licence text shipped as `OFL.txt` |

None of these needs a paid licence for release builds. `flutter_background_geolocation` does and is not used (`tools/check_rules.sh`).

## Relay server

| What | Licence |
|---|---|
| `ws` (development host only) | MIT |
| TypeScript, Vitest, Wrangler, tsx (build and test only, not deployed) | Apache-2.0 / MIT |

## Data and services used while running

| What | Terms that matter | How the app keeps them |
|---|---|---|
| OpenStreetMap data | ODbL: credit "© OpenStreetMap contributors" where the map is shown | credit line on the map, link to the copyright page, named in About |
| OpenMapTiles schema | credit required | in the credit line |
| OpenFreeMap tiles and style | free to use in apps, no key; asks for its credit line | credit line on the map; no bulk download of tiles |
| Photon (`photon.komoot.io`) | free public service, fair use, no heavy load | one request after a 400 ms pause, never per key press |
| Nominatim (`nominatim.openstreetmap.org`) | at most one request per second, an identifying User-Agent, no search-as-you-type | used only when the user presses search and Photon failed; one request per second at most; User-Agent set where the platform allows |
| OpenStreetMap tile servers | not for apps' bulk or offline use | not used at all |
| Public Valhalla demonstration server | not for published apps | not built in; the routing address is a setting |
| Cloudflare Workers (free plan) | the owner's own account and its limits | deploy is the owner's step |

In the browser the app cannot set its own User-Agent; Nominatim then sees the browser's and the page's address as referrer. If the web build is published, check that this is enough for Nominatim's policy or switch the fallback off on that platform.

## Before a release

- Read the terms above again; free services change them.
- Decide the app's own licence and add it to the repository; there is none yet.
- Check the collected licence page inside the built app.
