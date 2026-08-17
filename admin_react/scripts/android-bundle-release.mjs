#!/usr/bin/env node
import { existsSync } from "node:fs";
import { spawnSync } from "node:child_process";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { loadLocalEnv } from "./lib/load-local-env.mjs";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
loadLocalEnv(root);

function preferJdk21() {
  if (process.env.JAVA_HOME) {
    const javaExe = join(process.env.JAVA_HOME, "bin", "java.exe");
    if (existsSync(javaExe)) {
      const probe = spawnSync(javaExe, ["-version"], { encoding: "utf8" });
      const versionText = `${probe.stderr ?? ""}${probe.stdout ?? ""}`;
      if (/version "21/.test(versionText)) return;
    }
  }

  const candidates = [
    "C:\\Program Files\\Microsoft\\jdk-21.0.11.10-hotspot",
    "C:\\Program Files\\Microsoft\\jdk-21",
    "C:\\Program Files\\Eclipse Adoptium\\jdk-21",
  ];

  for (const candidate of candidates) {
    const javaExe = join(candidate, "bin", "java.exe");
    if (!existsSync(javaExe)) continue;
    process.env.JAVA_HOME = candidate;
    const pathKey = process.platform === "win32" ? "Path" : "PATH";
    const bin = join(candidate, "bin");
    process.env[pathKey] = process.env[pathKey]
      ? `${bin}${process.platform === "win32" ? ";" : ":"}${process.env[pathKey]}`
      : bin;
    console.log(`[android-bundle-release] JAVA_HOME=${candidate}`);
    return;
  }

  console.warn(
    "[android-bundle-release] Capacitor 8 exige JDK 21. Instale com: winget install Microsoft.OpenJDK.21",
  );
}

preferJdk21();
const androidDir = join(root, "android");
const gradlew = process.platform === "win32" ? "gradlew.bat" : "./gradlew";
const aabPath = join(androidDir, "app", "build", "outputs", "bundle", "release", "app-release.aab");

const required = [
  "ANDROID_KEYSTORE_PATH",
  "ANDROID_KEYSTORE_PASSWORD",
  "ANDROID_KEY_ALIAS",
  "ANDROID_KEY_PASSWORD",
];

const missing = required.filter((key) => !process.env[key]);
if (missing.length > 0) {
  console.error("Variáveis de assinatura release ausentes:");
  for (const key of missing) {
    console.error(`  - ${key}`);
  }
  console.error("\nConfigure-as ou use pnpm build:mobile:debug-apk para testes.");
  console.error("SHA-1 do keystore: pnpm mobile:print-sha1");
  process.exit(1);
}

if (!existsSync(process.env.ANDROID_KEYSTORE_PATH)) {
  console.error(`Keystore não encontrado: ${process.env.ANDROID_KEYSTORE_PATH}`);
  process.exit(1);
}

if (!process.env.VITE_CONVEX_URL) {
  console.warn("AVISO: VITE_CONVEX_URL não definida — o app pode apontar para backend incorreto.");
}

console.log("Gerando Android App Bundle (bundleRelease)...");
const build = spawnSync(gradlew, ["bundleRelease"], {
  cwd: androidDir,
  stdio: "inherit",
  shell: process.platform === "win32",
  env: process.env,
});

if (build.status !== 0) {
  process.exit(build.status ?? 1);
}

if (!existsSync(aabPath)) {
  console.error(`AAB não gerado em: ${aabPath}`);
  process.exit(1);
}

console.log("\nAAB gerado com sucesso:");
console.log(`  ${aabPath}`);
const symbolsPath = join(
  androidDir,
  "app",
  "build",
  "intermediates",
  "merged_native_libs",
  "release",
  "out",
  "lib",
);
if (existsSync(symbolsPath)) {
  console.log("\nSímbolos nativos de depuração disponíveis em:");
  console.log(`  ${symbolsPath}`);
  console.log(
    "\nPara enviar para Play Console, compacte essa pasta em ZIP e faça upload na página do release.",
  );
}
console.log("\nFaça upload na Play Console (Teste interno ou Teste fechado).");
