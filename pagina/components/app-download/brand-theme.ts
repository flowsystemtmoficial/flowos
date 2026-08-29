import type { CSSProperties } from "react";
import { brand } from "./site-data";

function normalizeHex(hex: string) {
  const value = hex.replace("#", "").trim();
  if (value.length === 3) {
    return value
      .split("")
      .map((c) => c + c)
      .join("");
  }
  return value;
}

function hexToRgb(hex: string) {
  const value = normalizeHex(hex);
  return {
    r: parseInt(value.slice(0, 2), 16),
    g: parseInt(value.slice(2, 4), 16),
    b: parseInt(value.slice(4, 6), 16),
  };
}

function readableOnColor(hex: string) {
  const { r, g, b } = hexToRgb(hex);
  const luminance = (0.299 * r + 0.587 * g + 0.114 * b) / 255;
  return luminance > 0.62 ? "#0B0C10" : "#F8F8F8";
}

export function getBrandThemeStyle() {
  const primary = `#${normalizeHex(brand.primaryColor)}`;
  const accent = `#${normalizeHex(brand.accentColor)}`;
  const highlight = `#${normalizeHex(brand.highlightColor)}`;
  const primaryRgb = hexToRgb(brand.primaryColor);

  return {
    "--primary": primary,
    "--primary-foreground": readableOnColor(brand.primaryColor),
    "--accent": accent,
    "--accent-foreground": readableOnColor(brand.accentColor),
    "--ring": primary,
    "--glow-primary": `rgba(${primaryRgb.r}, ${primaryRgb.g}, ${primaryRgb.b}, 0.45)`,
    "--gold-glow": `rgba(${primaryRgb.r}, ${primaryRgb.g}, ${primaryRgb.b}, 0.35)`,
    "--brand-highlight": highlight,
  } as CSSProperties;
}
