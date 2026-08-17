#!/usr/bin/env node
/**
 * Imprime SHA-1/SHA-256 dos keystores debug e release para configurar OAuth Android
 * no Google Cloud Console (docs/GOOGLE_OAUTH_SETUP.md).
 */
import { existsSync } from "node:fs";
import { homedir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { spawnSync } from "node:child_process";
import { loadLocalEnv } from "./lib/load-local-env.mjs";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
loadLocalEnv(root);

const ANDROID_PACKAGE = "com.fightflowtmx.app";

function runKeytool(args, label) {
  const result = spawnSync("keytool", args, {
    encoding: "utf8",
  });

  if (result.status !== 0) {
    console.error(`\n[${label}] keytool falhou:`);
    console.error(result.stderr || result.stdout);
    return false;
  }

  const sha1 = result.stdout.match(/SHA1:\s*([0-9A-F:]+)/i)?.[1];
  const sha256 = result.stdout.match(/SHA256:\s*([0-9A-F:]+)/i)?.[1];

  console.log(`\n=== ${label} ===`);
  if (sha1) console.log(`SHA-1:   ${sha1}`);
  if (sha256) console.log(`SHA-256: ${sha256}`);
  if (!sha1 && !sha256) {
    console.log(result.stdout.trim());
  }
  return true;
}

const debugKeystore = join(homedir(), ".android", "debug.keystore");

console.log(`FightFlow — fingerprints para OAuth Android (${ANDROID_PACKAGE})`);
console.log(
  "Cadastre em: Firebase → Configurações do projeto → Seu app Android → Impressões digitais SHA\n",
);

if (existsSync(debugKeystore)) {
  runKeytool(
    [
      "-list",
      "-v",
      "-keystore",
      debugKeystore,
      "-alias",
      "androiddebugkey",
      "-storepass",
      "android",
      "-keypass",
      "android",
    ],
    "Debug keystore (~/.android/debug.keystore)",
  );
} else {
  console.log("\n[Debug] Keystore não encontrado. Rode um build Android debug primeiro.");
}

const releasePath = process.env.ANDROID_KEYSTORE_PATH;
const releaseAlias = process.env.ANDROID_KEY_ALIAS;
const releaseStorePass = process.env.ANDROID_KEYSTORE_PASSWORD;
const releaseKeyPass = process.env.ANDROID_KEY_PASSWORD ?? releaseStorePass;

if (releasePath && releaseAlias && releaseStorePass) {
  if (!existsSync(releasePath)) {
    console.error(`\n[Release] ANDROID_KEYSTORE_PATH não existe: ${releasePath}`);
    process.exit(1);
  }
  const ok = runKeytool(
    [
      "-list",
      "-v",
      "-keystore",
      releasePath,
      "-alias",
      releaseAlias,
      "-storepass",
      releaseStorePass,
      "-keypass",
      releaseKeyPass,
    ],
    `Release keystore (${releasePath})`,
  );
  if (!ok) process.exit(1);
} else {
  console.log("\n[Release] Variáveis não definidas — defina antes de gerar SHA-1 de produção:");
  console.log("  ANDROID_KEYSTORE_PATH");
  console.log("  ANDROID_KEYSTORE_PASSWORD");
  console.log("  ANDROID_KEY_ALIAS");
  console.log("  ANDROID_KEY_PASSWORD (opcional, usa store password se omitido)");
  console.log("\nCrie o keystore com:");
  console.log(
    "  keytool -genkeypair -v -keystore fightflow-release.keystore -alias fightflow -keyalg RSA -keysize 2048 -validity 10000",
  );
}

console.log(
  "\nDepois de cadastrar os SHA-1, baixe novo google-services.json no Firebase e rode pnpm cap:sync",
);
