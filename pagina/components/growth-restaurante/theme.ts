export const DISPLAY = { fontFamily: "var(--font-anton), Impact, sans-serif" } as const;
export const BODY = { fontFamily: "var(--font-manrope), system-ui, sans-serif" } as const;

/** "#FF6B00" → "255 107 0" para usar em rgb(var(--gr) / alpha). */
export function rgb(hex: string) {
  const n = parseInt(hex.slice(1), 16);
  return `${(n >> 16) & 255} ${(n >> 8) & 255} ${n & 255}`;
}
