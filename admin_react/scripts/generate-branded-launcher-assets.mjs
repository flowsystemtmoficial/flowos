#!/usr/bin/env node
/**
 * Gera ícones e activity-alias Android para CTs com brandedLauncher.
 * Requer VITE_CONVEX_URL no ambiente.
 */
import { existsSync, readFileSync } from "node:fs";
import { mkdir, readFile, writeFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import sharp from "sharp";
import { ConvexHttpClient } from "convex/browser";
import { api } from "../../backend_convex/convex/_generated/api.js";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(__dirname, "..");
const androidRes = path.join(root, "android", "app", "src", "main", "res");
const manifestPath = path.join(root, "android", "app", "src", "main", "AndroidManifest.xml");
const assetsDir = path.join(root, "android", "app", "src", "main", "assets");
const manifestTsPath = path.join(root, "src", "lib", "branded-launcher-manifest.ts");

/** Carrega .env.local / .env para scripts Node (Vite não injeta env aqui). */
function loadEnvFiles() {
  for (const filename of [".env.local", ".env"]) {
    const filePath = path.join(root, filename);
    if (!existsSync(filePath)) continue;

    const content = readFileSync(filePath, "utf8");
    for (const line of content.split("\n")) {
      const trimmed = line.trim();
      if (!trimmed || trimmed.startsWith("#")) continue;
      const eq = trimmed.indexOf("=");
      if (eq === -1) continue;

      const key = trimmed.slice(0, eq).trim();
      let value = trimmed.slice(eq + 1).trim();
      if (
        (value.startsWith('"') && value.endsWith('"')) ||
        (value.startsWith("'") && value.endsWith("'"))
      ) {
        value = value.slice(1, -1);
      }

      if (process.env[key] === undefined) {
        process.env[key] = value;
      }
    }
  }
}

loadEnvFiles();

const FALLBACK_ADAPTIVE_BG = "#1a1a1a";
const ICON_CORNER_RADIUS_RATIO = 0.22;
/** Logo centralizada na zona segura (~62% do canvas), sem crop. */
const LOGO_SCALE = 0.62;

const ANDROID_MIPMAP = [
  { dir: "mipmap-mdpi", launcher: 48, foreground: 108 },
  { dir: "mipmap-hdpi", launcher: 72, foreground: 162 },
  { dir: "mipmap-xhdpi", launcher: 96, foreground: 216 },
  { dir: "mipmap-xxhdpi", launcher: 144, foreground: 324 },
  { dir: "mipmap-xxxhdpi", launcher: 192, foreground: 432 },
];

const ALIAS_START = "        <!-- BRANDED_LAUNCHER_ALIASES_START -->";
const ALIAS_END = "        <!-- BRANDED_LAUNCHER_ALIASES_END -->";

function sanitizeKey(subdomain) {
  const key = subdomain
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "_")
    .replace(/^_|_$/g, "");
  if (!key) throw new Error(`Subdomínio inválido: ${subdomain}`);
  return key;
}

function launcherLabel(ct) {
  const custom = ct.launcherDisplayName?.trim();
  if (custom) return custom.slice(0, 12);
  return ct.name.trim().slice(0, 12);
}

function escapeXml(value) {
  return value
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&apos;");
}

function parseHexColor(hex) {
  const match = /^#?([0-9a-f]{6})$/i.exec(hex);
  if (!match) {
    return { r: 26, g: 26, b: 26 };
  }
  const value = Number.parseInt(match[1], 16);
  return {
    r: (value >> 16) & 255,
    g: (value >> 8) & 255,
    b: value & 255,
  };
}

function rgbToHex(r, g, b) {
  return `#${[r, g, b].map((v) => v.toString(16).padStart(2, "0")).join("")}`;
}

async function downloadLogo(url) {
  const response = await fetch(url);
  if (!response.ok) {
    throw new Error(`Falha ao baixar logo (${response.status}): ${url}`);
  }
  const buffer = Buffer.from(await response.arrayBuffer());
  return sharp(buffer).trim({ threshold: 15 }).png().toBuffer();
}

async function applyRoundedCorners(buffer, size) {
  const radius = Math.round(size * ICON_CORNER_RADIUS_RATIO);
  const mask = Buffer.from(
    `<svg width="${size}" height="${size}"><rect width="${size}" height="${size}" rx="${radius}" ry="${radius}" fill="white"/></svg>`,
  );
  return sharp(buffer)
    .ensureAlpha()
    .composite([{ input: mask, blend: "dest-in" }])
    .png()
    .toBuffer();
}

/** Ícone legacy: logo proporcional, fundo neutro escuro (some com a gaveta). */
async function composeCtLauncherIcon(logoBuffer, size, bgRgb) {
  const logoSize = Math.round(size * LOGO_SCALE);
  const logo = await sharp(logoBuffer)
    .resize(logoSize, logoSize, {
      fit: "contain",
      background: { ...bgRgb, alpha: 1 },
    })
    .flatten({ background: bgRgb })
    .png()
    .toBuffer();

  const square = await sharp({
    create: {
      width: size,
      height: size,
      channels: 4,
      background: { ...bgRgb, alpha: 255 },
    },
  })
    .composite([{ input: logo, gravity: "center" }])
    .png()
    .toBuffer();

  return applyRoundedCorners(square, size);
}

/** Foreground adaptive: logo proporcional, opaca, sem crop. */
async function composeAdaptiveForeground(logoBuffer, size, bgRgb) {
  const logoSize = Math.round(size * LOGO_SCALE);
  const logo = await sharp(logoBuffer)
    .resize(logoSize, logoSize, {
      fit: "contain",
      background: { ...bgRgb, alpha: 1 },
    })
    .flatten({ background: bgRgb })
    .png()
    .toBuffer();

  return sharp({
    create: {
      width: size,
      height: size,
      channels: 4,
      background: { ...bgRgb, alpha: 255 },
    },
  })
    .composite([{ input: logo, gravity: "center" }])
    .png()
    .toBuffer();
}

/** Fundo neutro escuro — some na gaveta escura; só a logo fica visível. */
function resolveLauncherBackgroundColor(_logoBuffer, primaryColor) {
  if (primaryColor?.trim() && /^#?[0-9a-f]{6}$/i.test(primaryColor.trim())) {
    const hex = primaryColor.trim().startsWith("#")
      ? primaryColor.trim()
      : `#${primaryColor.trim()}`;
    return hex;
  }
  return FALLBACK_ADAPTIVE_BG;
}

async function writeCtMipmaps(key, logoBuffer, primaryColor) {
  const baseName = `ic_launcher_ct_${key}`;
  const backgroundColor = resolveLauncherBackgroundColor(logoBuffer, primaryColor);
  const bgRgb = parseHexColor(backgroundColor);

  for (const { dir, launcher, foreground } of ANDROID_MIPMAP) {
    const base = path.join(androidRes, dir);
    await mkdir(base, { recursive: true });

    const iconBuffer = await composeCtLauncherIcon(logoBuffer, launcher, bgRgb);
    await sharp(iconBuffer).toFile(path.join(base, `${baseName}.png`));
    await sharp(iconBuffer).toFile(path.join(base, `${baseName}_round.png`));

    const foregroundBuffer = await composeAdaptiveForeground(logoBuffer, foreground, bgRgb);
    await sharp(foregroundBuffer).toFile(path.join(base, `${baseName}_foreground.png`));
  }

  const adaptiveDir = path.join(androidRes, "mipmap-anydpi-v26");
  await mkdir(adaptiveDir, { recursive: true });
  const colorName = `ic_launcher_ct_${key}_background`;
  const adaptiveXml = [
    '<?xml version="1.0" encoding="utf-8"?>',
    '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">',
    `    <background android:drawable="@color/${colorName}"/>`,
    `    <foreground android:drawable="@mipmap/${baseName}_foreground"/>`,
    "</adaptive-icon>",
    "",
  ].join("\n");
  await writeFile(path.join(adaptiveDir, `${baseName}.xml`), adaptiveXml, "utf8");

  console.log(`Wrote mipmaps + adaptive icon for CT key=${key}`);
  return { colorName, backgroundColor };
}

function buildAliasXml(key, label) {
  const iconName = `ic_launcher_ct_${key}`;
  const stringName = `launcher_label_ct_${key}`;
  return [
    "        <activity-alias",
    `            android:name=".LauncherCt_${key}"`,
    '            android:targetActivity=".MainActivity"',
    '            android:enabled="false"',
    '            android:exported="true"',
    `            android:icon="@mipmap/${iconName}"`,
    `            android:roundIcon="@mipmap/${iconName}_round"`,
    `            android:label="@string/${stringName}">`,
    "            <intent-filter>",
    '                <action android:name="android.intent.action.MAIN" />',
    '                <category android:name="android.intent.category.LAUNCHER" />',
    "            </intent-filter>",
    "        </activity-alias>",
  ].join("\n");
}

async function writeStringsXml(ctEntries) {
  const lines = ['<?xml version="1.0" encoding="utf-8"?>', "<resources>"];
  for (const { key, label } of ctEntries) {
    lines.push(`    <string name="launcher_label_ct_${key}">${escapeXml(label)}</string>`);
  }
  lines.push("</resources>", "");
  const target = path.join(androidRes, "values", "branded_launcher_strings.xml");
  await writeFile(target, lines.join("\n"), "utf8");
  console.log(`Wrote ${target}`);
}

async function writeBackgroundColorsXml(colorEntries) {
  const lines = ['<?xml version="1.0" encoding="utf-8"?>', "<resources>"];
  for (const { colorName, backgroundColor } of colorEntries) {
    lines.push(`    <color name="${colorName}">${backgroundColor}</color>`);
  }
  lines.push("</resources>", "");
  const target = path.join(androidRes, "values", "branded_launcher_colors.xml");
  await writeFile(target, lines.join("\n"), "utf8");
  console.log(`Wrote ${target}`);
}

async function patchManifest(aliasBlocks) {
  let manifest = await readFile(manifestPath, "utf8");
  const startIdx = manifest.indexOf(ALIAS_START);
  const endIdx = manifest.indexOf(ALIAS_END);
  if (startIdx === -1 || endIdx === -1) {
    throw new Error(
      "Marcadores BRANDED_LAUNCHER_ALIASES_START/END não encontrados no AndroidManifest.xml",
    );
  }
  const before = manifest.slice(0, startIdx + ALIAS_START.length);
  const after = manifest.slice(endIdx);
  const body = aliasBlocks.length > 0 ? `\n${aliasBlocks.join("\n\n")}\n        ` : "\n        ";
  manifest = `${before}${body}${after}`;
  await writeFile(manifestPath, manifest, "utf8");
  console.log(`Updated ${manifestPath} (${aliasBlocks.length} CT aliases)`);
}

async function writeManifestFiles(ctManifestEntries, aliasNames) {
  const tsLines = [
    "/** Gerado por scripts/generate-branded-launcher-assets.mjs — não editar manualmente. */",
    "export type BrandedLauncherCtEntry = {",
    "  alias: string;",
    "  label: string;",
    "};",
    "",
    "export const BRANDED_LAUNCHER_MANIFEST = {",
    '  defaultAlias: "LauncherDefault",',
    "  cts: {",
  ];
  for (const [subdomain, entry] of Object.entries(ctManifestEntries)) {
    tsLines.push(
      `    ${JSON.stringify(subdomain)}: { alias: ${JSON.stringify(entry.alias)}, label: ${JSON.stringify(entry.label)} },`,
    );
  }
  tsLines.push("  } as Record<string, BrandedLauncherCtEntry>,", "};", "");
  await writeFile(manifestTsPath, tsLines.join("\n"), "utf8");
  console.log(`Wrote ${manifestTsPath}`);

  await mkdir(assetsDir, { recursive: true });
  const jsonPath = path.join(assetsDir, "branded-launcher-manifest.json");
  await writeFile(
    jsonPath,
    JSON.stringify({ defaultAlias: "LauncherDefault", aliases: aliasNames }, null, 2),
    "utf8",
  );
  console.log(`Wrote ${jsonPath}`);
}

async function fetchBrandedCts() {
  const convexUrl = process.env.VITE_CONVEX_URL || process.env.CONVEX_URL;
  if (!convexUrl) {
    console.warn(
      "[branded-launchers] VITE_CONVEX_URL/CONVEX_URL ausente — defina em .env.local ou no ambiente.",
    );
    return [];
  }

  console.log(`[branded-launchers] Convex: ${convexUrl}`);
  const client = new ConvexHttpClient(convexUrl);
  return await client.query(api.cts.listBrandedLauncherCts, {});
}

async function main() {
  const cts = await fetchBrandedCts();
  const ctEntries = [];
  const colorEntries = [];
  const aliasBlocks = [];
  const ctManifestEntries = {};
  const aliasNames = ["LauncherDefault"];

  for (const ct of cts) {
    if (!ct.logoUrl?.trim()) {
      console.warn(`[branded-launchers] CT ${ct.subdomain} sem logoUrl — ignorado.`);
      continue;
    }

    const key = sanitizeKey(ct.subdomain);
    const label = launcherLabel(ct);

    try {
      const logoBuffer = await downloadLogo(ct.logoUrl);
      const { colorName, backgroundColor } = await writeCtMipmaps(key, logoBuffer, ct.primaryColor);
      colorEntries.push({ colorName, backgroundColor });
    } catch (error) {
      console.warn(
        `[branded-launchers] CT ${ct.subdomain}: ${error instanceof Error ? error.message : error}`,
      );
      continue;
    }

    const alias = `LauncherCt_${key}`;
    ctEntries.push({ key, label });
    aliasBlocks.push(buildAliasXml(key, label));
    ctManifestEntries[ct.subdomain.toLowerCase()] = { alias, label };
    aliasNames.push(alias);
  }

  await writeStringsXml(ctEntries);
  await writeBackgroundColorsXml(colorEntries);
  await patchManifest(aliasBlocks);
  await writeManifestFiles(ctManifestEntries, aliasNames);

  console.log(`Done. ${ctEntries.length} CT(s) com ícone branded embutidos no APK.`);
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
