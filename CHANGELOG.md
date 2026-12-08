# Changelog

Every change a user can see. Newest first. Release notes are cut from here.

## 0.1.0 — not released

First version. Nothing has been published and no relay has been deployed. One code base for Android, the browser, Linux, Windows, macOS and iOS.

### The app

- Three languages: Persian, Arabic and English. A first run opens in the device's language when it is one of the three, otherwise in Persian; the language can be changed on the first page or in settings. Persian and Arabic read right to left. Distances, times and turn instructions are said in each language's own way.
- First-run page that says what the app sends and to whom, before anything is sent.
- Map of the world from OpenFreeMap with the user's own position.
- An account without e-mail, phone number or password: keys made on the device and a nine-character id.
- People: ask by id, accept, reject, cancel, block and unblock, remove; a private name for each person that never leaves the device; a safety code to compare.
- Sharing the live position with everyone on the people list, switched on by hand and off by hand; an explanation before the first use; a bar that always shows that sharing is on and who can see it.
- Other people's positions on the map while they share: live, old with its age, or gone.
- Place search (Photon, with Nominatim as fallback) with an explanation before the first use.
- Route to a place by car, motorcycle, bicycle or on foot through a routing server named in settings, with turn-by-turn progress and a new route when the route is left.
- Settings: language, relay address, routing address, connection test, account deletion, about and licences.
- When a device cannot show the map at all, the app says so above the empty map. Sharing the position and the people list keep working.

### Known limits

- Routing needs a Valhalla server that someone runs; none is built in.
- Sharing with the screen off is set up for Android only. On the other platforms the app must stay in front.
- The Arabic texts have not yet been read by a native speaker. Arabic shows Latin digits.
- No offline maps, no spoken directions, no groups, no history of positions.
- In the browser, the account keys are kept in site storage, not in a system key store.
- On Windows and Linux the map needs a graphics driver with Vulkan 1.1; older computers without one show no map.
