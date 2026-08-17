#!/usr/bin/env node
/**
 * Verifica pré-requisitos antes do build de release para Play Store.
 */
import { existsSync, readFileSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { loadLocalEnv } from "./lib/load-local-env.mjs";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const ANDROID_PACKAGE = "com.fightflowtmx.app";
loadLocalEnv(root);

let errors = 0;
let warnings = 0;

function fail(msg) {
  console.error(`  ✗ ${msg}`);
  errors += 1;
}

function warn(msg) {
  console.warn(`  ! ${msg}`);
  warnings += 1;
}

function ok(msg) {
  console.log(`  ✓ ${msg}`);
}

console.log("FightFlow — checklist de release Android\n");

const version = JSON.parse(readFileSync(join(root, "mobile-version.json"), "utf8"));
ok(`Versão mobile: ${version.versionName} (versionCode ${version.versionCode})`);

const keystorePath = process.env.ANDROID_KEYSTORE_PATH;
if (!keystorePath) {
  fail("ANDROID_KEYSTORE_PATH não definida");
} else if (!existsSync(keystorePath)) {
  fail(`Keystore não encontrado: ${keystorePath}`);
} else {
  ok("Keystore release encontrado");
}

for (const key of ["ANDROID_KEYSTORE_PASSWORD", "ANDROID_KEY_ALIAS", "ANDROID_KEY_PASSWORD"]) {
  if (process.env[key]) ok(`${key} definida`);
  else fail(`${key} não definida`);
}

if (!process.env.VITE_CONVEX_URL) {
  fail("VITE_CONVEX_URL não definida (build apontará para backend errado)");
} else if (process.env.VITE_CONVEX_URL.includes("your-deployment")) {
  fail("VITE_CONVEX_URL ainda é placeholder");
} else {
  ok(`VITE_CONVEX_URL=${process.env.VITE_CONVEX_URL}`);
}

const googleServices = join(root, "android", "app", "google-services.json");
if (!existsSync(googleServices)) {
  fail(
    "android/app/google-services.json ausente — baixe do Firebase (veja android/app/google-services.json.example)",
  );
} else {
  try {
    const gs = JSON.parse(readFileSync(googleServices, "utf8"));
    const clients = gs.client ?? [];
    const client =
      clients.find(
        (entry) => entry?.client_info?.android_client_info?.package_name === ANDROID_PACKAGE,
      ) ?? clients[0];
    const oauthClients = client?.oauth_client ?? [];
    const googleLoginEnabled =
      process.env.VITE_GOOGLE_LOGIN_ENABLED === "true" ||
      process.env.VITE_GOOGLE_LOGIN_ENABLED === "1";
    if (oauthClients.length === 0) {
      if (googleLoginEnabled) {
        warn(
          "google-services.json sem oauth_client — cadastre SHA-1 no Firebase e baixe o JSON de novo",
        );
      } else {
        ok("google-services.json OK (login Google desativado — oauth_client opcional)");
      }
    } else {
      ok(`google-services.json com ${oauthClients.length} oauth_client(s)`);
    }
    const pkg = client?.client_info?.android_client_info?.package_name;
    if (
      !clients.some(
        (entry) => entry?.client_info?.android_client_info?.package_name === ANDROID_PACKAGE,
      )
    ) {
      fail(`google-services.json sem client para ${ANDROID_PACKAGE}`);
    } else if (pkg !== ANDROID_PACKAGE) {
      fail(`Package no google-services.json (${pkg}) ≠ ${ANDROID_PACKAGE}`);
    } else {
      ok(`Package ${ANDROID_PACKAGE} no google-services.json`);
      const appId = client?.client_info?.mobilesdk_app_id;
      const duplicateId = clients.some(
        (entry) =>
          entry !== client &&
          entry?.client_info?.mobilesdk_app_id === appId &&
          entry?.client_info?.mobilesdk_app_id,
      );
      if (duplicateId) {
        warn(
          "mobilesdk_app_id duplicado entre apps — baixe o google-services.json de novo no Firebase",
        );
      }
    }
  } catch {
    fail("google-services.json inválido (JSON malformado)");
  }
}

const playIcon = join(root, "resources", "generated", "icon-play-store-512.png");
if (existsSync(playIcon)) ok("Ícone Play Store 512px presente");
else warn("Rode pnpm mobile:assets para gerar icon-play-store-512.png");

console.log(`\n${errors} erro(s), ${warnings} aviso(s)`);
if (errors > 0) {
  console.error("\nCorrija os erros antes de pnpm build:mobile:release");
  process.exit(1);
}

console.log("\nPronto para build. Rode: pnpm build:mobile:release");
if (warnings > 0) {
  console.log("Revise os avisos acima antes de publicar.");
}
