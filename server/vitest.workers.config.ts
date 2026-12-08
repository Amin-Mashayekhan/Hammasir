import { cloudflareTest } from '@cloudflare/vitest-plugin';
import { defineConfig } from 'vitest/config';

// Integration test of the Cloudflare glue inside workerd (Miniflare), using wrangler.jsonc.
// Run with `npm run test:workers`. Nothing here talks to Cloudflare's network.
export default defineConfig({
  plugins: [
    cloudflareTest({
      wrangler: { configPath: './wrangler.jsonc' },
      remoteBindings: false,
    }),
  ],
  test: {
    include: ['test/workers/**/*.test.ts'],
  },
});
