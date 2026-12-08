// Project types for `env` and `exports` from "cloudflare:workers" (used by the Workers tests).
// Keep in step with env.ts and wrangler.jsonc.
declare namespace Cloudflare {
  interface Env {
    RELAY: DurableObjectNamespace<import('./relay_object').RelayObject>;
    APP_MIN_VERSION?: string;
    APP_LATEST_VERSION?: string;
    APP_URL?: string;
  }
  interface GlobalProps {
    mainModule: typeof import('./worker');
    durableNamespaces: 'RelayObject';
  }
}
