#!/usr/bin/env node
/**
 * Gera ícones PNG para PWA a partir de cores da marca AutoFlow.
 * Uso: node scripts/generate-pwa-icons.mjs
 */

import { writeFileSync } from "node:fs";
import { resolve, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { Jimp } from "jimp";

const __dirname = dirname(fileURLToPath(import.meta.url));
const publicDir = resolve(__dirname, "../public");

const BG = 0x2563ebff;
const ACCENT = 0xc9a84cff;
const DARK = 0x0f0f0fff;

async function createIcon(size) {
  const image = new Jimp({ width: size, height: size, color: BG });
  const margin = Math.round(size * 0.12);
  const inner = size - margin * 2;

  for (let y = margin; y < margin + inner; y++) {
    for (let x = margin; x < margin + inner; x++) {
      const dx = Math.min(x - margin, margin + inner - 1 - x);
      const dy = Math.min(y - margin, margin + inner - 1 - y);
      const radius = Math.round(size * 0.14);
      if (dx < radius && dy < radius) {
        const cx = dx < radius ? (x < margin + radius ? margin + radius : margin + inner - radius) : x;
        const cy = dy < radius ? (y < margin + radius ? margin + radius : margin + inner - radius) : y;
        const dist = Math.hypot(x - cx, y - cy);
        if (dist > radius) continue;
      }
      image.setPixelColor(BG, x, y);
    }
  }

  const carY = Math.round(size * 0.52);
  const carH = Math.round(size * 0.14);
  const carW = Math.round(size * 0.5);
  const carX = Math.round((size - carW) / 2);

  for (let y = carY; y < carY + carH; y++) {
    for (let x = carX; x < carX + carW; x++) {
      image.setPixelColor(DARK, x, y);
    }
  }

  const wheelR = Math.max(2, Math.round(size * 0.045));
  const wheels = [
    [carX + Math.round(carW * 0.22), carY + carH],
    [carX + Math.round(carW * 0.78), carY + carH],
  ];
  for (const [cx, cy] of wheels) {
    for (let y = cy - wheelR; y <= cy + wheelR; y++) {
      for (let x = cx - wheelR; x <= cx + wheelR; x++) {
        if (x >= 0 && x < size && y >= 0 && y < size && (x - cx) ** 2 + (y - cy) ** 2 <= wheelR ** 2) {
          image.setPixelColor(DARK, x, y);
        }
      }
    }
  }

  const accentY = Math.round(size * 0.28);
  const accentH = Math.max(2, Math.round(size * 0.025));
  for (let y = accentY; y < accentY + accentH; y++) {
    for (let x = Math.round(size * 0.25); x < Math.round(size * 0.75); x++) {
      image.setPixelColor(ACCENT, x, y);
    }
  }

  return image;
}

const outputs = [
  { size: 180, name: "apple-touch-icon.png" },
  { size: 192, name: "icon-192.png" },
  { size: 512, name: "icon-512.png" },
];

for (const { size, name } of outputs) {
  const image = await createIcon(size);
  const buffer = await image.getBuffer("image/png");
  const path = resolve(publicDir, name);
  writeFileSync(path, buffer);
  console.log(`Wrote ${path} (${size}x${size})`);
}
