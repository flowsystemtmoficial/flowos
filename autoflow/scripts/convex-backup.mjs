import { mkdirSync, statSync } from "node:fs";
import { spawnSync } from "node:child_process";
import path from "node:path";

const args = process.argv.slice(2);
const isProd = args.includes("--prod");

const timestamp = new Date()
  .toISOString()
  .replace(/[:.]/g, "-")
  .slice(0, 19);

const backupsDir = path.resolve("backups");
mkdirSync(backupsDir, { recursive: true });

const zipPath = path.join(backupsDir, `fightflow-${timestamp}.zip`);

const convexArgs = [
  "convex",
  "export",
  "--path",
  zipPath,
  "--include-file-storage",
];

if (isProd) {
  convexArgs.push("--prod");
}

console.log(`[convex-backup] Exportando para ${zipPath}${isProd ? " (produção)" : " (dev)"}…`);

const result = spawnSync("npx", convexArgs, {
  stdio: "inherit",
  shell: true,
});

if (result.status !== 0) {
  console.error("[convex-backup] Falha na exportação.");
  process.exit(result.status ?? 1);
}

try {
  const { size } = statSync(zipPath);
  const mb = (size / (1024 * 1024)).toFixed(2);
  console.log(`[convex-backup] Concluído: ${zipPath} (${mb} MB)`);
} catch {
  console.log(`[convex-backup] Concluído: ${zipPath}`);
}
