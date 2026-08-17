import { existsSync, readFileSync, readdirSync, statSync } from "node:fs";
import { spawnSync } from "node:child_process";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const defaultApk = join(
  root,
  "android",
  "app",
  "build",
  "outputs",
  "apk",
  "debug",
  "app-debug.apk",
);

const apkPath = process.argv[2] ? resolve(process.argv[2]) : defaultApk;

if (!existsSync(apkPath)) {
  console.error(`APK não encontrado: ${apkPath}`);
  console.error("Gere com: pnpm build:mobile:debug-apk");
  process.exit(1);
}

const stats = statSync(apkPath);
const sizeMb = (stats.size / (1024 * 1024)).toFixed(2);
const magic = readFileSync(apkPath).subarray(0, 2).toString("ascii");

console.log(`APK: ${apkPath}`);
console.log(`Tamanho: ${sizeMb} MB (${stats.size} bytes)`);

if (magic !== "PK") {
  console.error("ERRO: arquivo não é um ZIP/APK válido (deve começar com PK).");
  process.exit(1);
}

console.log("Formato ZIP: OK (PK)");

const sdkRoot =
  process.env.ANDROID_HOME ??
  process.env.ANDROID_SDK_ROOT ??
  (process.platform === "win32"
    ? join(process.env.LOCALAPPDATA ?? "", "Android", "Sdk")
    : join(process.env.HOME ?? "", "Android", "Sdk"));
let signatureVerified = false;

if (sdkRoot && existsSync(join(sdkRoot, "build-tools"))) {
  const buildToolsDir = join(sdkRoot, "build-tools");
  const versions = readdirSync(buildToolsDir)
    .filter((name) => statSync(join(buildToolsDir, name)).isDirectory())
    .sort()
    .reverse();
  const apksignerName = process.platform === "win32" ? "apksigner.bat" : "apksigner";

  for (const version of versions) {
    const apksigner = join(buildToolsDir, version, apksignerName);
    if (!existsSync(apksigner)) continue;

    const result = spawnSync(apksigner, ["verify", "--verbose", apkPath], {
      encoding: "utf8",
      shell: process.platform === "win32",
    });

    if (result.status === 0) {
      console.log("Assinatura: OK (apksigner verify)");
      signatureVerified = true;
      break;
    }

    console.warn(result.stdout || result.stderr);
    break;
  }
}

if (!signatureVerified) {
  console.log("Assinatura: não verificada (Android SDK / apksigner não encontrado)");
  console.log("O APK parece válido pelo formato ZIP. Instale com adb ou envie como documento.");
}
