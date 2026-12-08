// The only place in the Cloudflare glue that reads the clock or the random source. Kept apart from
// relay_object.ts so that file can be checked mechanically for timers and clock calls.

import type { Clock, RandomBytes } from '../core/types';

export const systemClock: Clock = { now: () => Date.now() };

export const cryptoRandom: RandomBytes = (n) => crypto.getRandomValues(new Uint8Array(n));
