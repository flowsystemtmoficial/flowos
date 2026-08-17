import { spawnSync } from "node:child_process";

process.env.ANALYZE = "true";

const result = spawnSync("pnpm", ["exec", "vite", "build", "--config", "vite.config.ts"], {
  stdio: "inherit",
  shell: true,
  env: process.env,
});

process.exit(result.status ?? 1);
