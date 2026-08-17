"use node";

import { Jimp } from "jimp";
import {
  DEFAULT_FIGHTER_LAYOUT,
  FOOTER_OVERLAY_RATIO,
  POSTER_H,
  POSTER_W,
  type FighterLayout,
  type FighterSlot,
} from "./posterLayout";

export type CompositeFightPosterParams = {
  basePng: Buffer;
  photoLeft: Buffer | null;
  photoRight: Buffer | null;
  layout?: FighterLayout;
  foregroundPng?: Buffer | null;
  footerOverlayRatio?: number;
};

async function prepareFighterLayer(photoBuf: Buffer, slot: FighterSlot) {
  const img = await Jimp.read(photoBuf);
  img.cover({ w: Math.round(slot.width), h: Math.round(slot.height) });
  return img;
}

function resolveLayout(layout?: FighterLayout): FighterLayout {
  return layout ?? DEFAULT_FIGHTER_LAYOUT;
}

async function compositeForeground(work: Awaited<ReturnType<typeof Jimp.read>>, fgBuf: Buffer) {
  const fg = await Jimp.read(fgBuf);
  fg.contain({ w: POSTER_W, h: POSTER_H });
  const x = Math.round((POSTER_W - fg.width) / 2);
  const y = Math.round((POSTER_H - fg.height) / 2);
  work.composite(fg, x, y);
}

async function compositeFooterStrip(
  work: Awaited<ReturnType<typeof Jimp.read>>,
  base: Awaited<ReturnType<typeof Jimp.read>>,
  footerOverlayRatio: number,
) {
  const footerH = Math.max(1, Math.round(POSTER_H * footerOverlayRatio));
  const footerY = POSTER_H - footerH;
  const strip = base.clone().crop({ x: 0, y: footerY, w: POSTER_W, h: footerH });
  work.composite(strip, 0, footerY);
}

/**
 * Composição em camadas: base → fotos → foreground opcional → faixa de rodapé (nomes).
 */
export async function compositeFightPosterLayers(
  params: CompositeFightPosterParams,
): Promise<Buffer> {
  const {
    basePng,
    photoLeft,
    photoRight,
    layout,
    foregroundPng,
    footerOverlayRatio = FOOTER_OVERLAY_RATIO,
  } = params;

  const slots = resolveLayout(layout);
  const base = await Jimp.read(basePng);
  const work = base.clone();

  if (photoLeft) {
    const left = await prepareFighterLayer(photoLeft, slots.fighterA);
    work.composite(left, Math.round(slots.fighterA.x), Math.round(slots.fighterA.y));
  }
  if (photoRight) {
    const right = await prepareFighterLayer(photoRight, slots.fighterB);
    work.composite(right, Math.round(slots.fighterB.x), Math.round(slots.fighterB.y));
  }

  if (foregroundPng) {
    await compositeForeground(work, foregroundPng);
  }

  await compositeFooterStrip(work, base, footerOverlayRatio);

  return Buffer.from(await work.getBuffer("image/png"));
}

/** Reduz bandwidth do Convex storage (~70–85% vs PNG de pôster). */
export async function compressPosterJpeg(pngBuf: Buffer, quality = 82): Promise<Buffer> {
  const img = await Jimp.read(pngBuf);
  return Buffer.from(await img.getBuffer("image/jpeg", { quality }));
}

/** @deprecated Use compositeFightPosterLayers */
export async function compositeFightersOnPoster(
  basePng: Buffer,
  photoLeft: Buffer | null,
  photoRight: Buffer | null,
  layout?: FighterLayout,
  foregroundPng?: Buffer | null,
  footerOverlayRatio?: number,
): Promise<Buffer> {
  return compositeFightPosterLayers({
    basePng,
    photoLeft,
    photoRight,
    layout,
    foregroundPng,
    footerOverlayRatio,
  });
}
