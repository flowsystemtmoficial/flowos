import { v } from "convex/values";

export const fighterSlotValidator = v.object({
  x: v.number(),
  y: v.number(),
  width: v.number(),
  height: v.number(),
});

export const fighterLayoutValidator = v.object({
  fighterA: fighterSlotValidator,
  fighterB: fighterSlotValidator,
});

export type FighterSlot = {
  x: number;
  y: number;
  width: number;
  height: number;
};

export type FighterLayout = {
  fighterA: FighterSlot;
  fighterB: FighterSlot;
};

export const POSTER_W = 1024;
export const POSTER_H = 1536;

/** Fração inferior do pôster recomposta por cima (nomes / rodapé). */
export const FOOTER_OVERLAY_RATIO = 0.22;

/** Slots em pixels 1024×1536 — acima da faixa de rodapé (~22%). */
export const DEFAULT_FIGHTER_LAYOUT: FighterLayout = {
  fighterA: { x: 38, y: 280, width: 300, height: 620 },
  fighterB: { x: 686, y: 280, width: 300, height: 620 },
};
