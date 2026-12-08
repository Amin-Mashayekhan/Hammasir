# Walkthrough

What a person does to see that a build works. It needs two devices (or two browser profiles), called A and B, and a relay both can reach. Do it on a real device before a platform is called supported, and write the date into `docs/capabilities.md`.

Locally: `cd server && npm run dev:node`, then build or run the app with `--dart-define=HAMMASIR_RELAY_URL=ws://127.0.0.1:8787/v1/ws`. In one browser, `http://localhost:<port>` and `http://127.0.0.1:<port>` count as two devices, because each address has its own storage.

## The main path

1. **First run.** Open the app on A. The first page is in the phone's language if it is Persian, Arabic or English, otherwise in Persian. It says what the app sends and to whom (map tiles, search text, route end points, positions only while sharing, public keys). Nothing has been sent yet. Switch the language to Arabic: the page reads right to left, in Arabic. Switch to English, then back to Persian. Accept.
2. **Map.** The map of Tehran appears. At the bottom of the map stands "OpenFreeMap © OpenMapTiles · Data from OpenStreetMap"; a tap opens the licence page in the browser. The sharing bar says sharing is off and nobody sees the position.
3. **Own id.** Open the people page. A has an id of nine characters in three groups. Close and reopen the app: the id is the same.
4. **Request.** Do steps 1–3 on B. On B, type A's id (lower case and spaces are fine) and send. B lists it under sent requests. On A, without reloading, the request appears with Accept, Reject and Block.
5. **Accept.** Accept on A. Both lists now show the other as connected, sharing off.
6. **Safety code.** Open the person's menu on both sides and choose the safety code. Both show the same twelve digits.
7. **Share.** On A, flip the sharing switch. The first time, an explanation appears: who will see the position, how to stop, and (on platforms that cannot share behind the screen) that the app must stay in front. Confirm. The system asks for position access; allow "while using the app". The bar turns into "sharing is on" with the number of people who can see it and a Stop button. On Android a notification appears and cannot be swiped away.
8. **See.** On B, A's marker appears on the map within a few seconds. Tap it: name and "live". Walk or drive with A: the marker follows.
9. **Old.** Put A in flight mode. Within about a minute and a half B shows A's position as old, with its age, and then A as offline. Turn flight mode off: A reconnects by itself; sharing is still on on A, and B sees a fresh position.
10. **Stop.** Press Stop on A. A's marker disappears from B's map at once. On Android the notification is gone.
11. **Remove.** Share again on A. On B, remove A from the person's menu and confirm. A's marker is gone from B at once; on A, the list is empty and the bar says nobody can see the position.
12. **Search and route.** Search for a place; the first time, the app says where the text goes. Choose a result: the map moves there and the route panel opens. Without a routing server set in settings it says so. With one, the route is drawn; start navigation, leave the route, and see a new route asked for.
13. **Delete.** In settings, delete the account, tick the box and confirm. The app is back on the first-run page. On the other device the person is gone.

## Unhappy paths

Each line is something that goes wrong and what the app must show. "Tests" names where the rule is held without a device.

| What happens | What the user sees | Tests |
|---|---|---|
| Position access refused | Sharing stays off; a message says access is closed. | `core_promise_test`: "without the permission sharing does not start" |
| Access refused for good | The same, with a button to the device's settings. | `screens_test` |
| Position service switched off, or a device with no position at all | Sharing does not start; the message names the reason. | `core_promise_test`: "each reason the device cannot give a position has its own answer" |
| The sensor gives no position while sharing | Nothing is sent; the bar says the position is missing. Watchers see the last one turn old. | `core_promise_test` |
| No network at start | The map area is empty or partly drawn; a banner says the relay cannot be reached; attempts repeat after 1, 2, 4 … 60 s. | `relay_client_test`: back-off |
| Network lost while sharing | Sharing stays on locally; the bar says it waits for the relay. After reconnecting only the newest position is sent. | `core_promise_test` |
| The app is closed while sharing | Sharing is off at the next start, and never turns on by itself. | `core_promise_test` |
| The same account opens on a second connection | The first one stops and says so; it does not fight for the connection. | `relay_client_test`: replaced |
| The relay no longer knows the account | A banner offers to make a new account; matches are gone. | `relay_client_test` |
| The relay speaks only a newer protocol | "Update required"; no attempts. | `relay_client_test` |
| A mistyped id | Refused on the device by its check character; nothing is sent. | `people_test` |
| An id that does not exist, or a person who blocked you | Looks exactly like a request that waits. The app says it cannot know whether a request was seen. | `people_test`, server `matching.test.ts` |
| Removed or blocked by the other side while sharing | Their marker and yours go at once; your bar shows one person fewer. | `core_promise_test`, server `core_promise.test.ts` |
| A relay that lies (replays, own keys, a stranger's position) | Nothing is shown. | `core_promise_test`: dishonest relay |
| Search service busy or unreachable | "Could not search", told apart from "nothing found"; Retry. | `search_test` |
| No routing server set | The route panel says so and links to settings. | `route_test` |
| Routing server fails or has no route | The reason is named; an old route stays during navigation. | `route_test` |
| Map tiles cannot be loaded | A banner over the map that can be closed. | `overflow_test` (the banner fits); the real failure seen only as slow loading |
| The device cannot draw the map at all (Windows or Linux without a Vulkan driver) | A banner that says the map cannot be shown on this device and that sharing and the people list still work; a later loading failure does not replace it. | `screens_test`: "says so when the device cannot draw the map"; `app/test/maplibre_surface_test` |
| The app cannot open its own storage at start | A page in all three languages instead of an empty window. | — |
| Stored settings or people file damaged | Opens with defaults; the damaged file is kept beside it as `*.unreadable`. | `app/test/json_store_test` |
| Battery at 15 % or less while sharing (Android) | Positions go out half as often; the bar says so. | `lm_core` send policy tests |
| Text at twice its size on a small phone | Every page and dialog still fits or scrolls. | `overflow_test` |

## What was done so far

On 2026-12-08, in a desktop browser on the developer machine, against the development relay: steps 1 to 6, step 7 up to the system's question (the browser refused position access, and the app showed the refusal as described above), and step 11 without sharing. Steps 7 to 10 with a real position, step 12 with a routing server, and step 13 have not been done by hand anywhere. Steps 4 to 11 and 13 are also run by `app/test/relay_e2e_test.dart` with a simulated sensor against the real relay code.

The same day, on Windows (debug build, the developer machine, against the development relay): step 1 (and after a restart the app opened on the home screen, not on the first-run page), step 2 without the map, and the first half of step 3 (an id was made and shown; that it stays the same after a restart was not compared). The map could not be drawn on that machine (no Vulkan driver); see `docs/capabilities.md`.
