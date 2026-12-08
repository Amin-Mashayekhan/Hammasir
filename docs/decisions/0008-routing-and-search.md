# 0008 — Routing from a server the user names; search from two public services

Status: accepted for search; routing is provisional, 2026-12-08.

## Situation

Routing and place search need data and computing power the app does not have on the device, and there is no budget for a hosted service. Public routing servers are for demonstration and must not carry a published app.

## Decision

Routing:

- The app speaks the HTTP interface of the Valhalla routing engine (`lm_core/route/valhalla.dart`, `ValhallaHttpEngine`).
- No routing server is built into the app. The address is a setting (and can be given at build time with `HAMMASIR_ROUTING_URL`). With no address the route panel says that no routing server is set up and asks nobody.
- Following a route (progress, next turn, leaving the route, asking for a new route at most every 10 s) is computed on the device in the pure core.

Search:

- While typing: Photon (`photon.komoot.io`), after a pause of 400 ms and from three characters on.
- On pressing search: Photon first, then Nominatim (`nominatim.openstreetmap.org`) if Photon fails, at most one Nominatim request per second.
- The "search near" point is rounded to three decimals (about 100 m), so the exact position is not sent to the search service.
- Before the first search the app explains that the typed text goes to these services.
- The app names itself in the `User-Agent` header where the platform lets it.

## Consequences

- Out of the box the app shows the map, finds places and shares positions, but does not route. Someone must run a Valhalla server (the owner, at a cost, or a user for themselves) before routing works.
- Both search services are free public services with fair-use terms; heavy use by many users would need a hosted or own instance.
- Spoken turn instructions and routing on the device without a server (plan features) are not built.

## Not checked

Routing has never been run against a real Valhalla server: the public demonstration server could not be reached from the developer machine on 2026-12-08. The parser is tested only against answers written by hand from the engine's documentation. Search was tested against hand-written answers as well.
