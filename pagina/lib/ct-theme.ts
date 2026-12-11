import type { CSSProperties } from "react";
import type { CtTvProfile } from "@/lib/ct-patrocinios";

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

export function getCtThemeStyle(
  ct?: Pick<CtTvProfile, "primaryColor" | "secondaryColor"> | null,
): CSSProperties {
  const primaryHex = ct?.primaryColor?.trim();
  const secondaryHex = ct?.secondaryColor?.trim();
  if (!primaryHex && !secondaryHex) return {};

  const style: Record<string, string> = {};

  if (primaryHex) {
    const primary = `#${normalizeHex(primaryHex)}`;
    const { r, g, b } = hexToRgb(primaryHex);
    style["--gold"] = primary;
    style["--gold-dim"] = `color-mix(in srgb, ${primary} 40%, transparent)`;
    style["--ring"] = primary;
    style["--accent"] = primary;
    style["--glow-primary"] = `rgba(${r}, ${g}, ${b}, 0.45)`;
    style["--gold-glow"] = `rgba(${r}, ${g}, ${b}, 0.35)`;
  }

  if (secondaryHex) {
    const secondary = `#${normalizeHex(secondaryHex)}`;
    style["--ember"] = secondary;
    style["--primary"] = secondary;
  }

  return style as CSSProperties;
}
