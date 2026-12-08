import { defineConfig } from 'vitest/config';

// Node-side tests: core logic and the Node dev host. The Workers integration test has its own config
// (vitest.workers.config.ts, `npm run test:workers`).
export default defineConfig({
  test: {
    include: ['test/**/*.test.ts'],
    exclude: ['test/workers/**', 'node_modules/**'],
    environment: 'node',
  },
});
