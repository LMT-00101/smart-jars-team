import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    include: ['test/**/*.test.ts'],
    // Tests share one Firestore emulator; run files sequentially to avoid cross-test cleanup races.
    fileParallelism: false,
    testTimeout: 20000,
    hookTimeout: 20000,
  },
});
