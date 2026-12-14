import { defineConfig } from "vitest/config";
// API tests only. The library in packages/smqr runs its own: npm run test:lib
export default defineConfig({ test: { include: ["test/**/*.test.ts"], fileParallelism: false, testTimeout: 20000, hookTimeout: 30000 } });
