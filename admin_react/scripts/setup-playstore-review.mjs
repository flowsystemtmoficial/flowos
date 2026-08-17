#!/usr/bin/env node
/**
 * Provisiona conta admin de revisão Play Store no Convex (dev).
 * Lê PLAYSTORE_REVIEW_* de play-store-review.local.env ou .env.local.
 */
import { spawnSync } from "node:child_process";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { loadLocalEnv } from "./lib/load-local-env.mjs";

loadLocalEnv();

const root = join(fileURLToPath(new URL(".", import.meta.url)), "..");
const convexMain = join(root, "node_modules", "convex", "bin", "main.js");

function runConvex(args, label) {
  const result = spawnSync(process.execPath, [convexMain, ...args], {
    stdio: "inherit",
    env: process.env,
    cwd: root,
    shell: false,
  });
  if (result.error) {
    console.error(`${label} falhou:`, result.error.message);
    process.exit(1);
  }
  if (result.status !== 0) {
    process.exit(result.status ?? 1);
  }
}

const email = process.env.PLAYSTORE_REVIEW_EMAIL?.trim();
const password = process.env.PLAYSTORE_REVIEW_PASSWORD?.trim();
const subdomain = process.env.PLAYSTORE_REVIEW_CT_SUBDOMAIN?.trim() || "ctjhowntopteam";
const name = process.env.PLAYSTORE_REVIEW_NAME?.trim() || "Play Store Reviewer";

if (!email || !password) {
  console.error(
    "Defina PLAYSTORE_REVIEW_EMAIL e PLAYSTORE_REVIEW_PASSWORD em .env.local ou play-store-review.local.env",
  );
  process.exit(1);
}

const payload = { email, password, subdomain, name };

console.log(`Provisionando conta de revisão em ${subdomain} (${email})…`);

if (!process.env.SKIP_CONVEX_PUSH) {
  runConvex(["dev", "--once"], "convex dev --once");
}

runConvex(["run", "playStoreReview:provisionReviewAccount", JSON.stringify(payload)], "convex run");

console.log("\n✓ Conta de revisão provisionada. Teste com: pnpm playstore:review:test-login");
