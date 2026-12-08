# 0003 — MapLibre behind one interface; OpenFreeMap tiles; web engine shipped with the app

Status: accepted, 2026-12-08.

## Situation

The app needs a vector map on six platforms at no cost and without a key in the app. The map package is the largest outside dependency and the one most likely to change.

## Decision

- The renderer is the `maplibre` package (0.4.1), used only in `app/lib/map/maplibre_surface.dart`. Screens describe what to show with `MapSurfaceConfig` (style address, markers as widgets, lines, camera commands) and never import the map package.
- Tiles and style come from OpenFreeMap (`tiles.openfreemap.org`, style "liberty"): no key, no account, use in apps allowed. The notice it asks for ("OpenFreeMap © OpenMapTiles · Data from OpenStreetMap") is drawn by the home screen itself, always on the map; a tap opens the licence page.
- In the browser the map engine (`maplibre-gl` 6.21.0, `pmtiles` 4.5.0) is served from the app's own `web/vendor` folder, not from a public CDN.

## Consequences

- Replacing the renderer means rewriting one file.
- Markers are Flutter widgets placed over the map. That is simple and looks the same everywhere; with hundreds of markers it would be slow. The limit of 20 matches keeps it far from that.
- The vendored engine must be upgraded by hand together with the package (`app/web/vendor/README.md`).
- On native platforms the package downloads its prebuilt engine during the build, so a first build needs the network.
- On Windows and Linux the engine draws only through Vulkan 1.1 (the package's desktop code has no OpenGL path, although an OpenGL build of the C library exists). A computer without a Vulkan driver cannot draw the map at all: the developer laptop (Intel HD 5500 and AMD R9 M375 with 2015 drivers) is one. The runner then tells the screen through `MapSurfaceConfig.onCannotDraw`, and the screen says so above the empty map; people, search and sharing keep working. The package reports this failure only through `FlutterError.onError`, so the runner listens there until the map exists (`isMapStartFailure` in `app/lib/map/maplibre_surface.dart`); that label must be checked again with every upgrade of the package.
- OpenFreeMap is a free public service run on donations. If it goes away or changes its terms, the style address in `AppConfig.mapStyleUrl` is the one place to change; self-hosting the tiles is the fallback and costs storage and traffic.
- Offline map packs (feature F2 of the plan) are not built. The OpenStreetMap tile servers must not be used for that (`tools/check_rules.sh` rule 7).

## Not checked

The map was seen only in a desktop browser; Persian place names were drawn correctly joined and ordered there. On Windows it was seen failing to start for want of Vulkan, and the notice was seen in its place; a map drawn on Windows has not been seen. Text shaping on the other platforms, behaviour with no network, and memory use on a phone were not checked.
