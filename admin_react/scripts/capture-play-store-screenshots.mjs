#!/usr/bin/env node
/**
 * Captura screenshots de telefone (9:16) para a Play Store.
 *
 *   pnpm playstore:screenshots
 *   pnpm playstore:screenshots:auth
 */
import { chromium } from "playwright";
import { runPlayStoreCapture } from "./lib/play-store-screenshot-shared.mjs";

runPlayStoreCapture({ formFactorKey: "phone", chromium }).catch((error) => {
  console.error(error);
  process.exit(1);
});
