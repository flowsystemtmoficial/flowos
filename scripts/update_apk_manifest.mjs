#!/usr/bin/env node
import fs from "node:fs";
import path from "node:path";

const [manifestPath, entryJson] = process.argv.slice(2);
if (!manifestPath || !entryJson) {
  console.error("Uso: update_apk_manifest.mjs <manifest.json> <entry-json>");
  process.exit(1);
}

const entry = JSON.parse(entryJson);
const manifest = fs.existsSync(manifestPath)
  ? JSON.parse(fs.readFileSync(manifestPath, "utf8"))
  : { updatedAt: new Date().toISOString(), apps: [] };

const previous = (manifest.apps || []).find((app) => app.id === entry.id);
if (previous?.logo && !entry.logo) entry.logo = previous.logo;

manifest.apps = (manifest.apps || []).filter((app) => app.id !== entry.id);
manifest.apps.push(entry);
manifest.apps.sort((a, b) => {
  if (a.featured !== b.featured) return a.featured ? -1 : 1;
  return new Date(b.updatedAt).getTime() - new Date(a.updatedAt).getTime();
});
manifest.updatedAt = new Date().toISOString();

fs.mkdirSync(path.dirname(manifestPath), { recursive: true });
fs.writeFileSync(manifestPath, `${JSON.stringify(manifest, null, 2)}\n`);
