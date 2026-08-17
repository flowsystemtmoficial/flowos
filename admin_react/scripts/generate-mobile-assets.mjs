#!/usr/bin/env node
/**
 * Gera ícones FightFlow a partir de resources/icon-source.png (Logo.png).
 * Splash web usa resources/logo-primary.png (logo horizontal da marca):
 * - public/pwa-192.png, pwa-512.png, maskable-512.png, apple-touch-icon.png, splash-mark.png
 * - resources/icon.png (1024×1024, marca + fundo laranja)
 * - resources/splash.png (2732×2732)
 * - resources/generated/* (tamanhos para lojas)
 * - resources/generated/feature-graphic-play-store-1024x500.png
 * - android/app/src/main/res/mipmap-* e splash nativos
 * - ios/App/App/Assets.xcassets/AppIcon + Splash
 * - public/logo.svg, public/favicon.svg
 */
import { mkdir, copyFile, writeFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import sharp from "sharp";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(__dirname, "..");
const resourcesDir = path.join(root, "resources");
const iconSourcePath = path.join(resourcesDir, "icon-source.png");
const logoPrimaryPath = path.join(resourcesDir, "logo-primary.png");
const iconPath = path.join(resourcesDir, "icon.png");
const splashPath = path.join(resourcesDir, "splash.png");
const outDir = path.join(resourcesDir, "generated");
const publicDir = path.join(root, "public");

const BRAND_ORANGE = "#FF5500";
const BRAND_ORANGE_RGB = { r: 255, g: 85, b: 0 };
const SPLASH_BACKGROUND_RGB = { r: 5, g: 5, b: 5 };
const ICON_SIZE = 1024;
const SPLASH_SIZE = 2732;
const LOGO_SCALE = 0.52;
const MASKABLE_LOGO_SCALE = 0.5;
/** Logo horizontal primária em canvas quadrado (favicon/PWA web). */
const PRIMARY_LOGO_SCALE = 0.78;
const PRIMARY_MASKABLE_LOGO_SCALE = 0.68;
/** Zona segura do adaptive icon: círculo de 66 dp em canvas 108 dp (~61%). */
const ADAPTIVE_SAFE_ZONE_RATIO = 66 / 108;
/** Logo ocupa ~70% do diâmetro da zona segura (cantos da bbox não ultrapassam o círculo). */
const ADAPTIVE_FOREGROUND_FILL = 0.7;
const ADAPTIVE_FOREGROUND_LOGO_SCALE = ADAPTIVE_SAFE_ZONE_RATIO * ADAPTIVE_FOREGROUND_FILL;
/** Deslocamento óptico: punho estende para cima/direita — compensar para baixo/esquerda. */
const ADAPTIVE_OPTICAL_OFFSET_Y = 0.025;
const ADAPTIVE_OPTICAL_OFFSET_X = -0.015;
/** Raio dos cantos (~22% do lado), alinhado ao squircle comum de ícones iOS/PWA. */
const ICON_CORNER_RADIUS_RATIO = 0.22;

const ANDROID_MIPMAP = [
  { dir: "mipmap-mdpi", launcher: 48, foreground: 108 },
  { dir: "mipmap-hdpi", launcher: 72, foreground: 162 },
  { dir: "mipmap-xhdpi", launcher: 96, foreground: 216 },
  { dir: "mipmap-xxhdpi", launcher: 144, foreground: 324 },
  { dir: "mipmap-xxxhdpi", launcher: 192, foreground: 432 },
];

const ANDROID_SPLASH = [
  { dir: "drawable", width: 480, height: 320 },
  { dir: "drawable-port-mdpi", width: 320, height: 480 },
  { dir: "drawable-port-hdpi", width: 480, height: 800 },
  { dir: "drawable-port-xhdpi", width: 720, height: 1280 },
  { dir: "drawable-port-xxhdpi", width: 960, height: 1600 },
  { dir: "drawable-port-xxxhdpi", width: 1280, height: 1920 },
  { dir: "drawable-land-mdpi", width: 480, height: 320 },
  { dir: "drawable-land-hdpi", width: 800, height: 480 },
  { dir: "drawable-land-xhdpi", width: 1280, height: 720 },
  { dir: "drawable-land-xxhdpi", width: 1600, height: 960 },
  { dir: "drawable-land-xxxhdpi", width: 1920, height: 1280 },
];

const IOS_SPLASH_FILES = [
  "splash-2732x2732.png",
  "splash-2732x2732-1.png",
  "splash-2732x2732-2.png",
];

const SIZES = [48, 72, 96, 144, 192, 512, 1024];
const WEB_SVG_SIZE = 512;
const PLAY_STORE_FEATURE_WIDTH = 1024;
const PLAY_STORE_FEATURE_HEIGHT = 500;

let trimmedLogoCache = null;
let primaryLogoCache = null;

async function getPrimaryLogoTransparent() {
  if (!primaryLogoCache) {
    const primaryLogo = await sharp(logoPrimaryPath)
      .resize(1024, 1024, {
        fit: "contain",
        background: { r: 0, g: 0, b: 0, alpha: 0 },
      })
      .png()
      .toBuffer();
    primaryLogoCache = await sharp(await removeNearBlackBackground(primaryLogo))
      .trim()
      .png()
      .toBuffer();
  }
  return primaryLogoCache;
}

/** Remove padding branco/sombra e isola a marca do mockup. */
async function getTrimmedLogo() {
  if (!trimmedLogoCache) {
    trimmedLogoCache = await sharp(iconSourcePath).trim({ threshold: 15 }).png().toBuffer();
  }
  return trimmedLogoCache;
}

/** Ícone quadrado full-bleed: fundo escuro + marca centralizada. */
async function composeSquareIcon(size, logoScale = LOGO_SCALE) {
  const trimmed = await getTrimmedLogo();
  const logoSize = Math.round(size * logoScale);
  const logo = await sharp(trimmed)
    .resize(logoSize, logoSize, {
      fit: "contain",
      background: { r: 0, g: 0, b: 0, alpha: 0 },
    })
    .png()
    .toBuffer();

  return sharp({
    create: {
      width: size,
      height: size,
      channels: 4,
      background: SPLASH_BACKGROUND_RGB,
    },
  })
    .composite([{ input: logo, gravity: "centre" }])
    .png()
    .toBuffer();
}

/** Aplica máscara de cantos arredondados (transparente fora do retângulo arredondado). */
async function applyRoundedCorners(buffer, size, radiusRatio = ICON_CORNER_RADIUS_RATIO) {
  const radius = Math.round(size * radiusRatio);
  const mask = Buffer.from(
    `<svg width="${size}" height="${size}"><rect width="${size}" height="${size}" rx="${radius}" ry="${radius}" fill="white"/></svg>`,
  );
  return sharp(buffer)
    .ensureAlpha()
    .composite([{ input: mask, blend: "dest-in" }])
    .png()
    .toBuffer();
}

/** Ícone quadrado com fundo laranja + marca, cantos arredondados para PWA/nativo. */
async function composeRoundedSquareIcon(size, logoScale = LOGO_SCALE) {
  const square = await composeSquareIcon(size, logoScale);
  return applyRoundedCorners(square, size);
}

/** Ícone quadrado web: fundo escuro + logo primária horizontal centralizada. */
async function composePrimaryLogoSquareIcon(size, logoScale = PRIMARY_LOGO_SCALE) {
  const primaryLogo = await getPrimaryLogoTransparent();
  const logoSize = Math.round(size * logoScale);
  const logo = await sharp(primaryLogo)
    .resize(logoSize, logoSize, {
      fit: "contain",
      background: { r: 0, g: 0, b: 0, alpha: 0 },
    })
    .png()
    .toBuffer();

  return sharp({
    create: {
      width: size,
      height: size,
      channels: 4,
      background: SPLASH_BACKGROUND_RGB,
    },
  })
    .composite([{ input: logo, gravity: "centre" }])
    .png()
    .toBuffer();
}

/** Ícone quadrado web com cantos arredondados (favicon, apple-touch). */
async function composePrimaryLogoRoundedSquareIcon(size, logoScale = PRIMARY_LOGO_SCALE) {
  const square = await composePrimaryLogoSquareIcon(size, logoScale);
  return applyRoundedCorners(square, size);
}

/** Marca primária transparente em canvas quadrado (logo.svg web). */
async function composePrimaryLogoTransparentMark(size, logoScale = PRIMARY_LOGO_SCALE) {
  const primaryLogo = await getPrimaryLogoTransparent();
  const logoSize = Math.round(size * logoScale);
  const logo = await sharp(primaryLogo)
    .resize(logoSize, logoSize, {
      fit: "contain",
      background: { r: 0, g: 0, b: 0, alpha: 0 },
    })
    .png()
    .toBuffer();

  return sharp({
    create: {
      width: size,
      height: size,
      channels: 4,
      background: { r: 0, g: 0, b: 0, alpha: 0 },
    },
  })
    .composite([{ input: logo, gravity: "centre" }])
    .png()
    .toBuffer();
}

async function composeSplashAtSize(width, height) {
  const logoSize = Math.round(Math.min(width, height) * 0.42);
  const primaryLogo = await getPrimaryLogoTransparent();
  const logo = await sharp(primaryLogo)
    .resize(logoSize, logoSize, {
      fit: "contain",
      background: { r: 0, g: 0, b: 0, alpha: 0 },
    })
    .png()
    .toBuffer();

  return sharp({
    create: {
      width,
      height,
      channels: 4,
      background: SPLASH_BACKGROUND_RGB,
    },
  })
    .composite([{ input: logo, gravity: "centre" }])
    .png()
    .toBuffer();
}

/** Banner Play Store: 1024×500 px (gráfico de funcionalidades). */
async function composePlayStoreFeatureGraphic() {
  const { width, height } = {
    width: PLAY_STORE_FEATURE_WIDTH,
    height: PLAY_STORE_FEATURE_HEIGHT,
  };

  const backgroundSvg =
    Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}">
  <defs>
    <linearGradient id="g" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#050505"/>
      <stop offset="55%" stop-color="#121212"/>
      <stop offset="100%" stop-color="#1a0a00"/>
    </linearGradient>
    <radialGradient id="accent" cx="85%" cy="50%" r="55%">
      <stop offset="0%" stop-color="#FF5500" stop-opacity="0.35"/>
      <stop offset="100%" stop-color="#FF5500" stop-opacity="0"/>
    </radialGradient>
  </defs>
  <rect width="${width}" height="${height}" fill="url(#g)"/>
  <rect width="${width}" height="${height}" fill="url(#accent)"/>
  <rect x="0" y="0" width="6" height="${height}" fill="#FF5500"/>
</svg>`);

  const primaryLogo = await getPrimaryLogoTransparent();
  const logoHeight = Math.round(height * 0.42);
  const logo = await sharp(primaryLogo)
    .resize({ height: logoHeight, fit: "contain" })
    .png()
    .toBuffer();
  const logoMeta = await sharp(logo).metadata();
  const logoWidth = logoMeta.width ?? logoHeight;

  const textSvg = Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="520" height="200">
  <text x="0" y="72" fill="#FFFFFF" font-family="Arial, Helvetica, sans-serif" font-size="56" font-weight="700">FightFlow</text>
  <text x="0" y="118" fill="#FF5500" font-family="Arial, Helvetica, sans-serif" font-size="26" font-weight="600">Gestão para artes marciais</text>
  <text x="0" y="158" fill="#B3B3B3" font-family="Arial, Helvetica, sans-serif" font-size="20">Alunos · Pix · Turmas · Portal</text>
</svg>`);

  const logoLeft = Math.round(width * 0.07);
  const logoTop = Math.round((height - logoHeight) / 2);
  const textLeft = logoLeft + logoWidth + Math.round(width * 0.05);
  const textTop = Math.round((height - 200) / 2);

  return sharp(backgroundSvg)
    .composite([
      { input: logo, left: logoLeft, top: logoTop },
      { input: textSvg, left: textLeft, top: textTop },
    ])
    .png()
    .toBuffer();
}

function buildEmbeddedSvg(pngBuffer, { backgroundColor } = {}) {
  const base64 = pngBuffer.toString("base64");
  const background = backgroundColor
    ? `<rect width="${WEB_SVG_SIZE}" height="${WEB_SVG_SIZE}" fill="${backgroundColor}"/>`
    : "";
  return [
    `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${WEB_SVG_SIZE} ${WEB_SVG_SIZE}">`,
    background,
    `<image href="data:image/png;base64,${base64}" width="${WEB_SVG_SIZE}" height="${WEB_SVG_SIZE}"/>`,
    "</svg>",
  ].join("");
}

/** Foreground do adaptive icon: marca branca transparente na zona segura. */
async function composeAdaptiveForeground(size) {
  const trimmed = await getTrimmedLogo();
  const logoSize = Math.round(size * ADAPTIVE_FOREGROUND_LOGO_SCALE);
  const logo = await sharp(trimmed)
    .resize(logoSize, logoSize, {
      fit: "contain",
      background: { r: 0, g: 0, b: 0, alpha: 0 },
    })
    .png()
    .toBuffer();

  const { width: logoWidth = logoSize, height: logoHeight = logoSize } =
    await sharp(logo).metadata();
  const offsetY = Math.round(size * ADAPTIVE_OPTICAL_OFFSET_Y);
  const offsetX = Math.round(size * ADAPTIVE_OPTICAL_OFFSET_X);
  const left = Math.round((size - logoWidth) / 2) + offsetX;
  const top = Math.round((size - logoHeight) / 2) + offsetY;

  return sharp({
    create: {
      width: size,
      height: size,
      channels: 4,
      background: { r: 0, g: 0, b: 0, alpha: 0 },
    },
  })
    .composite([{ input: logo, left, top }])
    .png()
    .toBuffer();
}

async function composeTransparentMark(size, logoScale = LOGO_SCALE) {
  const trimmed = await getTrimmedLogo();
  const logoSize = Math.round(size * logoScale);
  const logo = await sharp(trimmed)
    .resize(logoSize, logoSize, {
      fit: "contain",
      background: { r: 0, g: 0, b: 0, alpha: 0 },
    })
    .png()
    .toBuffer();

  return sharp({
    create: {
      width: size,
      height: size,
      channels: 4,
      background: { r: 0, g: 0, b: 0, alpha: 0 },
    },
  })
    .composite([{ input: logo, gravity: "centre" }])
    .png()
    .toBuffer();
}

async function writeWebSvgAssets() {
  await mkdir(publicDir, { recursive: true });

  const logoBuffer = await composePrimaryLogoTransparentMark(WEB_SVG_SIZE);
  const logoSvg = buildEmbeddedSvg(logoBuffer);
  const logoTarget = path.join(publicDir, "logo.svg");
  await writeFile(logoTarget, logoSvg, "utf8");
  console.log(`Wrote ${logoTarget}`);

  const faviconBuffer = await composePrimaryLogoRoundedSquareIcon(WEB_SVG_SIZE);
  const faviconSvg = buildEmbeddedSvg(faviconBuffer);
  const faviconTarget = path.join(publicDir, "favicon.svg");
  await writeFile(faviconTarget, faviconSvg, "utf8");
  console.log(`Wrote ${faviconTarget}`);
}

/** Remove fundo preto conectado às bordas (preserva silhueta interna escura). */
async function removeNearBlackBackground(buffer, threshold = 40) {
  const { data, info } = await sharp(buffer)
    .ensureAlpha()
    .raw()
    .toBuffer({ resolveWithObject: true });

  const { width, height } = info;
  const visited = new Uint8Array(width * height);
  const queue = [];

  const isBackground = (idx) => {
    const offset = idx * 4;
    return (
      data[offset] <= threshold && data[offset + 1] <= threshold && data[offset + 2] <= threshold
    );
  };

  const seed = (x, y) => {
    const idx = y * width + x;
    if (!visited[idx] && isBackground(idx)) {
      visited[idx] = 1;
      queue.push(idx);
    }
  };

  for (let x = 0; x < width; x++) {
    seed(x, 0);
    seed(x, height - 1);
  }
  for (let y = 0; y < height; y++) {
    seed(0, y);
    seed(width - 1, y);
  }

  while (queue.length > 0) {
    const idx = queue.shift();
    if (idx === undefined) break;

    data[idx * 4 + 3] = 0;

    const x = idx % width;
    const y = Math.floor(idx / width);
    const neighbors = [];
    if (x > 0) neighbors.push(idx - 1);
    if (x < width - 1) neighbors.push(idx + 1);
    if (y > 0) neighbors.push(idx - width);
    if (y < height - 1) neighbors.push(idx + width);

    for (const neighbor of neighbors) {
      if (!visited[neighbor] && isBackground(neighbor)) {
        visited[neighbor] = 1;
        queue.push(neighbor);
      }
    }
  }

  return sharp(data, {
    raw: { width, height, channels: 4 },
  })
    .png()
    .toBuffer();
}

async function writeSplashMark() {
  await mkdir(publicDir, { recursive: true });
  const target = path.join(publicDir, "splash-mark.png");
  const logoTransparentTarget = path.join(publicDir, "logo-transparent.png");

  const transparentLogo = await getPrimaryLogoTransparent();
  await sharp(transparentLogo).png().toFile(target);
  await sharp(transparentLogo).png().toFile(logoTransparentTarget);
  console.log(`Wrote ${target}`);
  console.log(`Wrote ${logoTransparentTarget}`);
}

async function writePwaIcons() {
  await mkdir(publicDir, { recursive: true });

  const anyIcon512 = await composePrimaryLogoSquareIcon(512);
  for (const { file, size } of [
    { file: "pwa-192.png", size: 192 },
    { file: "pwa-512.png", size: 512 },
  ]) {
    const target = path.join(publicDir, file);
    await sharp(anyIcon512).resize(size, size).toFile(target);
    console.log(`Wrote ${target}`);
  }

  const appleBuffer = await composePrimaryLogoRoundedSquareIcon(180);
  const appleTarget = path.join(publicDir, "apple-touch-icon.png");
  await sharp(appleBuffer).toFile(appleTarget);
  console.log(`Wrote ${appleTarget}`);

  const maskableBuffer = await composePrimaryLogoSquareIcon(512, PRIMARY_MASKABLE_LOGO_SCALE);
  const maskableTarget = path.join(publicDir, "maskable-512.png");
  await sharp(maskableBuffer).toFile(maskableTarget);
  console.log(`Wrote ${maskableTarget}`);
}

async function writeSourceAssets() {
  await mkdir(resourcesDir, { recursive: true });

  const iconBuffer = await composeRoundedSquareIcon(ICON_SIZE);
  await sharp(iconBuffer).toFile(iconPath);
  console.log(`Wrote ${iconPath}`);

  const splashBuffer = await composeSplashAtSize(SPLASH_SIZE, SPLASH_SIZE);
  await sharp(splashBuffer).toFile(splashPath);
  console.log(`Wrote ${splashPath}`);

  return iconBuffer;
}

async function writeGeneratedSizes() {
  await mkdir(outDir, { recursive: true });
  const icon = sharp(iconPath);

  for (const size of SIZES) {
    const target = path.join(outDir, `icon-${size}.png`);
    await icon.clone().resize(size, size).toFile(target);
    console.log(`Wrote ${target}`);
  }

  await copyFile(iconPath, path.join(outDir, "icon-play-store-512.png"));
  await copyFile(iconPath, path.join(outDir, "icon-app-store-1024.png"));

  const featureGraphic = await composePlayStoreFeatureGraphic();
  const featureTarget = path.join(outDir, "feature-graphic-play-store-1024x500.png");
  await sharp(featureGraphic).toFile(featureTarget);
  console.log(`Wrote ${featureTarget}`);
}

async function deployAndroidAssets() {
  const androidRes = path.join(root, "android", "app", "src", "main", "res");
  const icon = sharp(iconPath);

  for (const { dir, launcher, foreground } of ANDROID_MIPMAP) {
    const base = path.join(androidRes, dir);
    await mkdir(base, { recursive: true });

    const launcherTarget = path.join(base, "ic_launcher.png");
    await icon.clone().resize(launcher, launcher).toFile(launcherTarget);
    await copyFile(launcherTarget, path.join(base, "ic_launcher_round.png"));

    const foregroundBuffer = await composeAdaptiveForeground(foreground);
    await sharp(foregroundBuffer).toFile(path.join(base, "ic_launcher_foreground.png"));
    console.log(`Wrote Android ${dir} icons`);
  }

  await writeFile(
    path.join(androidRes, "values", "ic_launcher_background.xml"),
    `<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="ic_launcher_background">#050505</color>\n</resources>\n`,
  );
  console.log("Updated ic_launcher_background.xml");

  for (const { dir, width, height } of ANDROID_SPLASH) {
    const target = path.join(androidRes, dir, "splash.png");
    const splashBuffer = await composeSplashAtSize(width, height);
    await sharp(splashBuffer).toFile(target);
    console.log(`Wrote Android ${dir}/splash.png`);
  }
}

async function deployIosAssets() {
  const appIconDir = path.join(root, "ios", "App", "App", "Assets.xcassets", "AppIcon.appiconset");
  const splashDir = path.join(root, "ios", "App", "App", "Assets.xcassets", "Splash.imageset");

  await copyFile(iconPath, path.join(appIconDir, "AppIcon-512@2x.png"));
  console.log("Wrote iOS AppIcon-512@2x.png");

  for (const filename of IOS_SPLASH_FILES) {
    await copyFile(splashPath, path.join(splashDir, filename));
    console.log(`Wrote iOS ${filename}`);
  }
}

async function deployNativeAssets() {
  await deployAndroidAssets();
  await deployIosAssets();
}

async function main() {
  await writeSourceAssets();
  await writeSplashMark();
  await writePwaIcons();
  await writeWebSvgAssets();
  await writeGeneratedSizes();
  await deployNativeAssets();
  console.log("Done. Ícones PWA, SVGs web e nativos Android/iOS atualizados.");
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
