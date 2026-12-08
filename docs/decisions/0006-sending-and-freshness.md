# 0006 — A position is sent once; an old position is marked old

Status: accepted, 2026-12-08.

## Situation

The second half of the promise: a shown position is fresh or clearly marked as old. A device may stand still, lose its sensor, lose the network or be killed, and the people watching must be able to tell these apart from "is here now".

## Decision

Sender (`ShareEngine`, rules in `lm_core/share/send_policy.dart`):

- A new position goes out as soon as the pace allows: every 5 s while moving fast or navigating, 10 s otherwise, 60 s while standing still, doubled at 15 % battery or less. With nobody online to receive, nothing is sent and the sensor runs at its cheapest.
- A position is never sent twice. When no new position has come for the longer of the pace and 30 s, the device is asked to measure again. If it cannot, nothing is sent and the screen says that the position is missing.
- Each position carries the number of seconds until the next one is expected.
- Nothing is queued while the connection is down. After a reconnect only the newest position is sent.
- Sharing never starts by itself: not after a restart of the app, not after a reconnect.
- Stopping is local first: the sensor is released and sending stops at once, even if the relay cannot be told.

Receiver (`lm_core/presence/presence.dart`):

- A position is "live" until the announced seconds plus 30 s of grace have passed, and never for less than 60 s. After that it is shown as old, with its age.
- Age is measured against the relay's clock, not the device's, so a wrong device clock does not make an old position look new.
- When the sender stops, is removed or goes offline, the marker is removed or marked at once.

## Consequences

- A watcher never sees a repeated old position presented as new.
- A device that stands still with a sleeping sensor may show as "old" to watchers although nothing is wrong. That is the honest reading of what is known.
- Positions made while offline are lost on purpose; there is no track of where someone was.
- The paces are constants in one file; changing them changes battery use and how "live" the map feels, and needs measurement on real phones.

## Not checked

Battery use and the real arrival times of positions on a phone, with the screen off or in power saving, have not been measured. The numbers above are chosen, not tuned.
