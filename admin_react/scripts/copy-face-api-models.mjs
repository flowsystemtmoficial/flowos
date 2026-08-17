import { cpSync, existsSync, mkdirSync, readdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const sourceDir = join(root, "node_modules", "@vladmandic", "face-api", "model");
const targetDir = join(root, "public", "models", "face-api");

if (!existsSync(sourceDir)) {
  console.warn("face-api models not found in node_modules — skipping copy.");
  process.exit(0);
}

mkdirSync(targetDir, { recursive: true });

for (const file of readdirSync(sourceDir)) {
  cpSync(join(sourceDir, file), join(targetDir, file), { force: true });
}

console.log(`Copied face-api models to ${targetDir}`);
