# Vendored browser libraries

The web map engine is shipped with the app instead of being fetched from a public CDN at run time, so
that the app makes no network request outside its closed list (see `CLAUDE.md`) and still starts when
the CDN is unreachable.

| Folder | Package | Version | Licence |
|---|---|---|---|
| `maplibre-gl/` | `maplibre-gl` (npm) | 6.21.0 | BSD-3-Clause |
| `pmtiles/` | `pmtiles` (npm) | 4.5.0 | BSD-3-Clause |

To upgrade: `npm pack maplibre-gl@<version>`, copy `dist/maplibre-gl.mjs`, `maplibre-gl-worker.mjs`,
`maplibre-gl-shared.mjs`, `maplibre-gl.css` and the licence; same for `pmtiles` (`dist/pmtiles.js`).
The major version of `maplibre-gl` must be the one `maplibre_web` supports. Do it as a change of its
own and look at the map in a browser afterwards.
