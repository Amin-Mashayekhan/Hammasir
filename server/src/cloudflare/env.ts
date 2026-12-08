import type { RelayObject } from './relay_object';

export interface Env {
  RELAY: DurableObjectNamespace<RelayObject>;
  /** Values for `hello.app` (wrangler.jsonc "vars"). */
  APP_MIN_VERSION?: string;
  APP_LATEST_VERSION?: string;
  APP_URL?: string;
}
