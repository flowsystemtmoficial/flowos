#!/usr/bin/env node
/**
 * Captura screenshots de tablet 7" (9:16) para a Play Store.
 *
 * Requisitos Play Console:
 *   - Proporção 9:16 ou 16:9
 *   - Cada lado entre 320 px e 3840 px
 *   - PNG ou JPEG, até 8 MB
 *
 *   pnpm playstore:screenshots:tablet7
 *   pnpm playstore:screenshots:tablet7:auth
 */
import { chromium } from "playwright";
import { runPlayStoreCapture } from "./lib/play-store-screenshot-shared.mjs";

runPlayStoreCapture({ formFactorKey: "tablet-7", chromium }).catch((error) => {
  console.error(error);
  process.exit(1);
});
