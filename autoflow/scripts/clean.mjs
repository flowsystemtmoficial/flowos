import { rmSync } from "node:fs";

const args = new Set(process.argv.slice(2));
const includeDeps = args.has("--deps");

const paths = [
  "dist",
  "tmp",
  ".vite",
  "convex-site-generated.ts",
  "convex-site-generated.js",
];

if (includeDeps) {
  paths.push("node_modules");
}

let removed = 0;
for (const p of paths) {
  try {
    rmSync(p, { recursive: true, force: true });
    removed += 1;
  } catch {
    // ignore
  }
}

console.log(
  `[clean] Removidos (ou já ausentes): ${removed}/${paths.length}${includeDeps ? " (inclui deps)" : ""}`,
);
