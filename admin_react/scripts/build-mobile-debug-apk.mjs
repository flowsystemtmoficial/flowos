import { cpSync, existsSync, mkdirSync, readFileSync } from "node:fs";
import { spawnSync } from "node:child_process";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const gradlew = process.platform === "win32" ? "gradlew.bat" : "./gradlew";
const androidDir = join(root, "android");
const apkSource = join(androidDir, "app", "build", "outputs", "apk", "debug", "app-debug.apk");

const version = JSON.parse(readFileSync(join(root, "mobile-version.json"), "utf8"));
const distDir = join(root, "dist", "mobile");
const apkDist = join(distDir, `FightFlow-${version.versionName}-debug.apk`);

console.log("Gerando APK debug (assembleDebug)...");
const build = spawnSync(gradlew, ["assembleDebug"], {
  cwd: androidDir,
  stdio: "inherit",
  shell: process.platform === "win32",
});

if (build.status !== 0) {
  process.exit(build.status ?? 1);
}

if (!existsSync(apkSource)) {
  console.error(`APK não gerado em: ${apkSource}`);
  process.exit(1);
}

mkdirSync(distDir, { recursive: true });
cpSync(apkSource, apkDist, { force: true });

console.log("\nAPK gerado com sucesso:");
console.log(`  Gradle: ${apkSource}`);
console.log(`  Cópia para envio: ${apkDist}`);
console.log(`  Versão: ${version.versionName} (versionCode ${version.versionCode})`);
console.log("\nValidando APK...");
const verify = spawnSync(
  process.execPath,
  [join(root, "scripts", "verify-mobile-apk.mjs"), apkDist],
  { stdio: "inherit", cwd: root },
);

if (verify.status !== 0) {
  process.exit(verify.status ?? 1);
}

console.log("\nPara instalar no celular:");
console.log("  1. Envie o arquivo como DOCUMENTO no WhatsApp (não só link do Drive)");
console.log("  2. Ou faça upload no Drive → no celular use ⋮ → Download");
console.log("  3. Instale pela pasta Downloads / Arquivos (não pelo preview do WhatsApp)");
console.log(
  `  4. Tamanho esperado no celular: ~${Math.round(readFileSync(apkDist).length / 1_000_000)} MB`,
);
console.log("\nXiaomi / Redmi / POCO (MIUI / HyperOS):");
console.log(
  "  - Se o tamanho bate (~33–35 MB) e ainda dá erro, é bloqueio da MIUI, não APK corrompido",
);
console.log("  - Desative 'Otimização MIUI' ou 'Otimização do sistema' em Opções do desenvolvedor");
console.log("  - Instale tocando na notificação do Gerenciador de Downloads da MIUI");
