import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { defineConfig } from 'vitest/config';

const here = dirname(fileURLToPath(import.meta.url));

/**
 * The config lives beside the tests rather than at `functions/` root so that
 * `tsc` (which compiles `src` only, per ../tsconfig.json) and the deploy
 * pipeline never see it. Root is pinned explicitly because `--config` does not
 * move Vite's root.
 */
export default defineConfig({
  root: resolve(here, '..'),
  test: {
    include: ['test/**/*.test.ts'],
    setupFiles: ['test/support/setup-env.ts'],
    // One Firestore emulator, one Auth emulator, and every file wipes them
    // before each test. Running files in parallel would have them deleting
    // each other's fixtures mid-assertion.
    fileParallelism: false,
    // Emulator round trips, `revokeRefreshTokens` waits, and 50-entry consent
    // histories. Generous, but a timeout that fires on a slow CI runner is a
    // flaky gate, and a flaky gate gets disabled.
    testTimeout: 30_000,
    hookTimeout: 30_000,
    reporters: ['verbose'],
  },
});
