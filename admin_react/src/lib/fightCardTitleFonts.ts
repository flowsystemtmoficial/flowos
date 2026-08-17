/**
 * Fontes do card de duelo. Arquivos em `public/fonts/fightcard/`.
 */

/** 1ª linha do título (ex.: ITAPIPOCA) — clássica e sólida. */
export const CITY_TITLE_FONTS = [
  {
    id: "impact-italic",
    label: "Impact Italic",
    family: '"Impact Italic", Impact, "Arial Narrow", sans-serif',
    cssStyle: "italic" as const,
  },
  {
    id: "machine",
    label: "Machine",
    family: '"Machine", "Arial Black", sans-serif',
    cssStyle: "normal" as const,
  },
  {
    id: "league-gothic-italic",
    label: "League Gothic Italic",
    family: '"League Gothic Italic", "League Gothic", sans-serif',
    cssStyle: "italic" as const,
  },
] as const;

export type CityTitleFontId = (typeof CITY_TITLE_FONTS)[number]["id"];

export const DEFAULT_CITY_TITLE_FONT_ID: CityTitleFontId = "impact-italic";

export function isCityTitleFontId(value: string): value is CityTitleFontId {
  return CITY_TITLE_FONTS.some((f) => f.id === value);
}

export function getCityTitleFont(id: CityTitleFontId) {
  return CITY_TITLE_FONTS.find((f) => f.id === id) ?? CITY_TITLE_FONTS[0];
}

export function getCityTitleFontFamily(id: CityTitleFontId) {
  return getCityTitleFont(id).family;
}

export async function loadCityTitleFont(id: CityTitleFontId, fontSizePx = 88) {
  const { family } = getCityTitleFont(id);
  if (!document?.fonts?.load) return;
  try {
    await document.fonts.load(`${fontSizePx}px ${family}`);
    await document.fonts.ready;
  } catch {
    // fallback silencioso
  }
}

/** Subtítulo (ex.: 2ª edição) — condensada via Google Fonts. */
export const SUBTITLE_FONTS = [
  {
    id: "bebas-neue",
    label: "Bebas Neue",
    family: '"Bebas Neue", sans-serif',
    fontWeight: "400",
  },
  {
    id: "oswald",
    label: "Oswald",
    family: '"Oswald", sans-serif',
    fontWeight: "700",
  },
  {
    id: "anton",
    label: "Anton",
    family: '"Anton", sans-serif',
    fontWeight: "400",
  },
] as const;

export type SubtitleFontId = (typeof SUBTITLE_FONTS)[number]["id"];

export const DEFAULT_SUBTITLE_FONT_ID: SubtitleFontId = "bebas-neue";

export function isSubtitleFontId(value: string): value is SubtitleFontId {
  return SUBTITLE_FONTS.some((f) => f.id === value);
}

export function getSubtitleFont(id: SubtitleFontId) {
  return SUBTITLE_FONTS.find((f) => f.id === id) ?? SUBTITLE_FONTS[0];
}

export function getSubtitleFontFamily(id: SubtitleFontId) {
  return getSubtitleFont(id).family;
}

function primaryFontName(family: string) {
  return family.match(/^"([^"]+)"/)?.[1] ?? family;
}

export async function loadSubtitleFont(id: SubtitleFontId, fontSizePx = 38) {
  if (!document?.fonts?.load) return;
  const { family, fontWeight } = getSubtitleFont(id);
  const name = primaryFontName(family);
  try {
    await document.fonts.load(`${fontWeight} ${fontSizePx}px "${name}"`);
    await document.fonts.ready;
  } catch {
    // fallback silencioso
  }
}

let googleSubtitleFontsInjected = false;

/** Bebas Neue, Oswald e Anton (Google Fonts, OFL). */
export function injectFightCardGoogleFonts() {
  if (googleSubtitleFontsInjected || typeof document === "undefined") return;
  googleSubtitleFontsInjected = true;
  if (document.getElementById("fightcard-google-fonts")) return;
  const link = document.createElement("link");
  link.id = "fightcard-google-fonts";
  link.rel = "stylesheet";
  link.href =
    "https://fonts.googleapis.com/css2?family=Anton&family=Bebas+Neue&family=Oswald:wght@400;500;600;700&display=swap";
  document.head.appendChild(link);
}

/** 2ª linha do título (ex.: FIGHT) — display / brush. */
export const FIGHT_TITLE_FONTS = [
  {
    id: "road-rage",
    label: "Road Rage",
    family: '"Road Rage", cursive',
    cssStyle: "normal" as const,
  },
  {
    id: "true-lies",
    label: "True Lies",
    family: '"True Lies", cursive',
    cssStyle: "normal" as const,
  },
  {
    id: "edo-sz",
    label: "Edo SZ",
    family: '"Edo SZ", cursive',
    cssStyle: "normal" as const,
  },
  {
    id: "levi-brush",
    label: "Levi Brush",
    family: '"Levi Brush", cursive',
    cssStyle: "normal" as const,
  },
] as const;

export type FightTitleFontId = (typeof FIGHT_TITLE_FONTS)[number]["id"];

export const DEFAULT_FIGHT_TITLE_FONT_ID: FightTitleFontId = "road-rage";

export function isFightTitleFontId(value: string): value is FightTitleFontId {
  return FIGHT_TITLE_FONTS.some((f) => f.id === value);
}

export function getFightTitleFont(id: FightTitleFontId) {
  return FIGHT_TITLE_FONTS.find((f) => f.id === id) ?? FIGHT_TITLE_FONTS[0];
}

export function getFightTitleFontFamily(id: FightTitleFontId) {
  return getFightTitleFont(id).family;
}

export async function loadFightTitleFont(id: FightTitleFontId, fontSizePx = 88) {
  const { family } = getFightTitleFont(id);
  if (!document?.fonts?.load) return;
  try {
    await document.fonts.load(`${fontSizePx}px ${family}`);
    await document.fonts.ready;
  } catch {
    // fallback silencioso
  }
}

export async function preloadFightCardFonts() {
  injectFightCardGoogleFonts();
  await Promise.all([
    ...CITY_TITLE_FONTS.map((f) => loadCityTitleFont(f.id)),
    ...FIGHT_TITLE_FONTS.map((f) => loadFightTitleFont(f.id)),
    ...SUBTITLE_FONTS.map((f) => loadSubtitleFont(f.id)),
  ]);
}

/** @deprecated Use preloadFightCardFonts */
export const preloadFightTitleFonts = preloadFightCardFonts;

const FONT_FILE_BY_ID: Record<string, string> = {
  "impact-italic": "impact-italic",
  machine: "machine",
  "league-gothic-italic": "league-gothic-italic",
  "road-rage": "road-rage",
  "true-lies": "true-lies",
  "edo-sz": "edo-sz",
  "levi-brush": "levi-brush",
};

let fontsCssInjected = false;

/** Registra @font-face com BASE_URL do Vite (deploy em subpath). */
export function injectFightCardFontFaces() {
  injectFightCardGoogleFonts();
  if (fontsCssInjected || typeof document === "undefined") return;
  fontsCssInjected = true;
  const base = (import.meta as { env?: { BASE_URL?: string } }).env?.BASE_URL ?? "/";
  const root = base.endsWith("/") ? base : `${base}/`;

  const allFonts = [...CITY_TITLE_FONTS, ...FIGHT_TITLE_FONTS];
  const rules = allFonts
    .map((font) => {
      const file = FONT_FILE_BY_ID[font.id];
      const quotedName = font.family.match(/^"([^"]+)"/)?.[1] ?? font.id;
      return `
@font-face {
  font-family: "${quotedName}";
  src: url("${root}fonts/fightcard/${file}.woff2") format("woff2"),
       url("${root}fonts/fightcard/${file}.woff") format("woff");
  font-weight: normal;
  font-style: ${font.cssStyle};
  font-display: swap;
}`;
    })
    .join("\n");

  const el = document.createElement("style");
  el.setAttribute("data-fightcard-fonts", "true");
  el.textContent = rules;
  document.head.appendChild(el);
}
