#!/usr/bin/env node
/**
 * Captura screenshots de tablet 10" (9:16) para a Play Store.
 *
 * Requisitos Play Console:
 *   - Proporção 9:16 ou 16:9
 *   - Cada lado entre 1080 px e 7680 px
 *   - PNG ou JPEG, até 8 MB
 *
 *   pnpm playstore:screenshots:tablet10
 *   pnpm playstore:screenshots:tablet10:auth
 */
import { chromium } from "playwright";
import { runPlayStoreCapture } from "./lib/play-store-screenshot-shared.mjs";

runPlayStoreCapture({ formFactorKey: "tablet-10", chromium }).catch((error) => {
  console.error(error);
  process.exit(1);
});
