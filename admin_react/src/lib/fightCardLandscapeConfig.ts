import type { FightCardKonvaElement } from "@/components/FightCardKonvaEditor";
import { sortElementsByZIndex } from "@/components/FightCardKonvaEditor";
import { splitLocationAndCity } from "@/components/FightCardKonvaFooter";
import { FOOTER_CELL_H, FOOTER_CELL_W } from "@/components/FightCardKonvaFooter";

export const FIGHT_CARD_LANDSCAPE = {
  canvasWidth: 1274,
  canvasHeight: 718,
  maxPreviewWidth: 920,
  backgroundPublicPath: "fundo.png",
} as const;

/** Fotos e nomes dos lutadores no card paisagem. */
export const LANDSCAPE_FIGHTER_LAYOUT = {
  photoWidth: 300,
  photoHeight: 480,
  /** Espaço entre a base da foto e o topo do painel de nome. */
  photoGapAboveName: 12,
  nameWidth: 340,
  nameHeight: 64,
  nameFontSize: 56,
} as const;

/** Tipografia fixa dos nomes dos lutadores no card paisagem. */
export const LANDSCAPE_FIGHTER_NAME_TYPOGRAPHY = {
  fontFamily: '"Norwester", sans-serif',
  fontStyle: "normal" as const,
  fontSize: LANDSCAPE_FIGHTER_LAYOUT.nameFontSize,
  fill: "#ffffff",
} as const;

/**
 * Centros dos painéis de nome no fundo.png (666×375 na arte de referência).
 * Escalados para o canvas 1274×718 em `landscapeBottomNameRect`.
 */
export const LANDSCAPE_BOTTOM_NAME_PANELS = {
  sourceWidth: 666,
  sourceHeight: 375,
  nameA: { cx: 149.5, cy: 331 },
  nameB: { cx: 515.5, cy: 331 },
} as const;

function landscapeBottomNameRect(id: "nameA" | "nameB") {
  const { nameWidth, nameHeight } = LANDSCAPE_FIGHTER_LAYOUT;
  const canvasW = FIGHT_CARD_LANDSCAPE.canvasWidth;
  const canvasH = FIGHT_CARD_LANDSCAPE.canvasHeight;
  const { sourceWidth, sourceHeight, nameA, nameB } = LANDSCAPE_BOTTOM_NAME_PANELS;
  const sx = canvasW / sourceWidth;
  const sy = canvasH / sourceHeight;
  const { cx, cy } = id === "nameA" ? nameA : nameB;
  return {
    x: cx * sx - nameWidth / 2,
    y: cy * sy - nameHeight / 2,
    width: nameWidth,
    height: nameHeight,
  };
}

function landscapeBottomPhotoRect(nameRect: ReturnType<typeof landscapeBottomNameRect>) {
  const { photoWidth, photoHeight, photoGapAboveName } = LANDSCAPE_FIGHTER_LAYOUT;
  return {
    x: nameRect.x + (nameRect.width - photoWidth) / 2,
    y: nameRect.y - photoGapAboveName - photoHeight,
    width: photoWidth,
    height: photoHeight,
  };
}

function landscapeFighterPhotoElement(
  id: "photoA" | "photoB",
  zIndex: number,
): FightCardKonvaElement {
  const nameRect = landscapeBottomNameRect(id === "photoA" ? "nameA" : "nameB");
  return {
    id,
    type: "photo",
    ...landscapeBottomPhotoRect(nameRect),
    zIndex,
    draggable: true,
  };
}

/** Garante photoA/photoB no layout (ex.: config salva antiga sem fotos). */
export function ensureLandscapeFighterPhotos(
  elements: FightCardKonvaElement[],
): FightCardKonvaElement[] {
  const next = [...elements];
  if (!next.some((e) => e.id === "photoA")) {
    next.push(landscapeFighterPhotoElement("photoA", 10));
  }
  if (!next.some((e) => e.id === "photoB")) {
    next.push(landscapeFighterPhotoElement("photoB", 20));
  }
  return next;
}

/** Tamanhos exatos no canvas (px) — ITAPIPOCA / FIGHT / 2ª EDIÇÃO / data / local / idade. */
export const LANDSCAPE_CANVAS_FONT_SIZES = {
  title1: 54.3,
  title2: 78.7,
  subtitle: 26.3,
  eventDate: 31.5,
  headerLocation: 16.6,
  headerAgeLabel: 15.9,
  headerAgeValue: 26.6,
  headerHeightLabel: 15.9,
  headerHeightValue: 26.6,
  headerWeightLabel: 15.9,
  headerWeightValue: 26.6,
  headerTeamLabel: 15.9,
  headerTeamValue: 26.6,
} as const;

/** Tipografia fixa do título ITAPIPOCA / FIGHT no card paisagem. */
export const LANDSCAPE_TITLE_TYPOGRAPHY = {
  fontFamily: '"Tomorrow", sans-serif',
  fontStyle: "bold italic" as const,
  cityLine: { fontSize: LANDSCAPE_CANVAS_FONT_SIZES.title1, fill: "#ffffff" },
  fightLine: { fontSize: LANDSCAPE_CANVAS_FONT_SIZES.title2, fill: "#c89a3a" },
} as const;

/** Tipografia fixa do subtítulo (ex.: 2ª edição) no card paisagem. */
export const LANDSCAPE_SUBTITLE_TYPOGRAPHY = {
  fontFamily: '"Norwester", sans-serif',
  fontStyle: "normal" as const,
  line: { fontSize: LANDSCAPE_CANVAS_FONT_SIZES.subtitle, fill: "#c89a3a" },
} as const;

/** Tipografia fixa da data do evento no cabeçalho (ex.: Dia 28 de Setembro). */
export const LANDSCAPE_EVENT_DATE_TYPOGRAPHY = {
  fontFamily: '"Norwester", sans-serif',
  fontStyle: "normal" as const,
  line: { fontSize: LANDSCAPE_CANVAS_FONT_SIZES.eventDate, fill: "#c89a3a" },
  /** Espaçamento entre letras para preencher a faixa central. */
  letterSpacing: 6,
} as const;

/** Tipografia fixa do local no cabeçalho (ex.: ginásio + endereço). */
export const LANDSCAPE_HEADER_LOCATION_TYPOGRAPHY = {
  fontFamily: '"Norwester", sans-serif',
  fontStyle: "normal" as const,
  line: { fontSize: LANDSCAPE_CANVAS_FONT_SIZES.headerLocation, fill: "#ffffff" },
  lineHeight: 1.25,
  lineCount: 2,
} as const;

/** Tipografia das faixas de estatística no cabeçalho (idade, altura, …). */
export const LANDSCAPE_HEADER_STAT_TYPOGRAPHY = {
  fontFamily: '"Norwester", sans-serif',
  fontStyle: "normal" as const,
  label: { fontSize: LANDSCAPE_CANVAS_FONT_SIZES.headerAgeLabel, fill: "#c89a3a" },
  value: { fontSize: LANDSCAPE_CANVAS_FONT_SIZES.headerAgeValue, fill: "#ffffff" },
} as const;

/** @deprecated Use LANDSCAPE_HEADER_STAT_TYPOGRAPHY */
export const LANDSCAPE_HEADER_AGE_TYPOGRAPHY = LANDSCAPE_HEADER_STAT_TYPOGRAPHY;

export const LANDSCAPE_HEADER_HEIGHT_TYPOGRAPHY = LANDSCAPE_HEADER_STAT_TYPOGRAPHY;

export const LANDSCAPE_HEADER_WEIGHT_TYPOGRAPHY = LANDSCAPE_HEADER_STAT_TYPOGRAPHY;

export const LANDSCAPE_HEADER_TEAM_TYPOGRAPHY = LANDSCAPE_HEADER_STAT_TYPOGRAPHY;

/** IDs do cabeçalho fixo (não arrastável) no card paisagem. */
export const LANDSCAPE_FIXED_HEADER_IDS = [
  "title1",
  "title2",
  "subtitle",
  "headerDate",
  "headerLocation",
  "headerAgeA",
  "headerAgeLabel",
  "headerAgeB",
  "headerHeightA",
  "headerHeightLabel",
  "headerHeightB",
  "headerWeightA",
  "headerWeightLabel",
  "headerWeightB",
  "headerTeamA",
  "headerTeamLabel",
  "headerTeamB",
  "nameA",
  "nameB",
] as const;

/** Formata a data do evento para o cabeçalho paisagem. */
export function formatLandscapeHeaderDate(ts: number): string {
  const d = new Date(ts);
  if (Number.isNaN(d.getTime())) return "";
  const day = d.getDate();
  const month = d.toLocaleDateString("pt-BR", { month: "long" });
  const monthLabel = month.charAt(0).toUpperCase() + month.slice(1);
  return `Dia ${day} de ${monthLabel}`;
}

/** Formata o local do evento para o cabeçalho paisagem (2 linhas, maiúsculas). */
export function formatLandscapeHeaderLocation(raw?: string | null): string {
  const { location, city } = splitLocationAndCity(raw ?? undefined);
  if (!location && !city) return "";
  const line1 = location.toUpperCase();
  const line2 = city?.toUpperCase();
  return line2 ? `${line1}\n${line2}` : line1;
}

/** Formata altura em cm para o cabeçalho paisagem (ex.: 1,72 M). */
export function formatLandscapeHeaderHeight(cm?: number): string {
  if (cm == null || !Number.isFinite(cm) || cm <= 0) return "";
  const meters = cm / 100;
  return `${meters.toFixed(2).replace(".", ",")} M`;
}

/** Formata peso em kg para o cabeçalho paisagem (ex.: 66,0 KG). */
export function formatLandscapeHeaderWeight(kg?: number): string {
  if (kg == null || !Number.isFinite(kg) || kg <= 0) return "";
  return `${kg.toFixed(1).replace(".", ",")} KG`;
}

/** Formata equipe do inscrito para o cabeçalho paisagem (ex.: TEAM TOP TEAM). */
export function formatLandscapeHeaderTeam(team?: string | null): string {
  const s = (team ?? "").trim();
  if (!s) return "";
  return s.toUpperCase();
}

/** Espaçamento uniforme entre ITAPIPOCA, FIGHT e 2ª EDIÇÃO. */
const LANDSCAPE_HEADER_LINE_GAP = 4;
/** Desloca ITAPIPOCA / FIGHT / 2ª EDIÇÃO para baixo na moldura dourada (px). */
const LANDSCAPE_TITLE_BLOCK_SHIFT_Y = 24;
/** Espaço extra entre 2ª EDIÇÃO e a data (faixa larga abaixo da moldura). */
const LANDSCAPE_HEADER_DATE_GAP = 52;
/** Espaço extra entre a data e o local. */
const LANDSCAPE_HEADER_LOCATION_GAP = 10;
/** Espaço extra entre o local e a faixa de idade. */
const LANDSCAPE_HEADER_AGE_GAP = 52;
/** Faixas de estatística compactas e centralizadas (ex.: 27 · IDADE · 28). */
const LANDSCAPE_HEADER_STAT_VALUE_COL_WIDTH = 58;
const LANDSCAPE_HEADER_STAT_LABEL_COL_WIDTH = 72;
const LANDSCAPE_HEADER_STAT_INNER_GAP = 28;
/** Espaço entre faixas empilhadas (idade → altura → peso → equipe). */
const LANDSCAPE_HEADER_STAT_ROW_GAP = 35;
/** Largura da faixa da data — preenche a área central do card. */
const LANDSCAPE_EVENT_DATE_BLOCK_WIDTH = 1240;

/** Calcula posições centralizadas na moldura dourada com espaçamento uniforme. */
export function computeLandscapeHeaderLayout() {
  const { cityLine, fightLine } = LANDSCAPE_TITLE_TYPOGRAPHY;
  const { line } = LANDSCAPE_SUBTITLE_TYPOGRAPHY;
  const { line: eventDateLine } = LANDSCAPE_EVENT_DATE_TYPOGRAPHY;
  const { line: headerLocationLine, lineHeight, lineCount } = LANDSCAPE_HEADER_LOCATION_TYPOGRAPHY;
  const { value: headerStatValueLine } = LANDSCAPE_HEADER_STAT_TYPOGRAPHY;
  const blockWidth = 580;
  const title1Height = Math.ceil(cityLine.fontSize) + 1;
  const title2Height = Math.ceil(fightLine.fontSize) + 1;
  const subtitleHeight = Math.ceil(line.fontSize) + 2;
  const eventDateHeight = Math.ceil(eventDateLine.fontSize) + 4;
  const headerLocationHeight = Math.ceil(headerLocationLine.fontSize * lineCount * lineHeight) + 2;
  const headerStatRowHeight = Math.ceil(headerStatValueLine.fontSize) + 4;
  const titlesBlockHeight =
    title1Height +
    LANDSCAPE_HEADER_LINE_GAP +
    title2Height +
    LANDSCAPE_HEADER_LINE_GAP +
    subtitleHeight;
  /** Centro vertical da moldura — trio ITAPIPOCA / FIGHT / 2ª EDIÇÃO. */
  const frameCenterY = 76 + LANDSCAPE_TITLE_BLOCK_SHIFT_Y;
  const title1Y = Math.round(frameCenterY - titlesBlockHeight / 2);
  const title2Y = title1Y + title1Height + LANDSCAPE_HEADER_LINE_GAP;
  const subtitleY = title2Y + title2Height + LANDSCAPE_HEADER_LINE_GAP;
  const eventDateY =
    subtitleY + subtitleHeight + LANDSCAPE_HEADER_DATE_GAP - LANDSCAPE_TITLE_BLOCK_SHIFT_Y;
  const headerLocationY = eventDateY + eventDateHeight + LANDSCAPE_HEADER_LOCATION_GAP;
  const headerAgeY = headerLocationY + headerLocationHeight + LANDSCAPE_HEADER_AGE_GAP;
  const headerHeightY = headerAgeY + headerStatRowHeight + LANDSCAPE_HEADER_STAT_ROW_GAP;
  const headerWeightY = headerHeightY + headerStatRowHeight + LANDSCAPE_HEADER_STAT_ROW_GAP;
  const headerTeamY = headerWeightY + headerStatRowHeight + LANDSCAPE_HEADER_STAT_ROW_GAP;
  return {
    blockWidth,
    eventDateBlockWidth: LANDSCAPE_EVENT_DATE_BLOCK_WIDTH,
    headerStatBlockWidth:
      LANDSCAPE_HEADER_STAT_VALUE_COL_WIDTH * 2 +
      LANDSCAPE_HEADER_STAT_LABEL_COL_WIDTH +
      LANDSCAPE_HEADER_STAT_INNER_GAP * 2,
    headerStatValueColWidth: LANDSCAPE_HEADER_STAT_VALUE_COL_WIDTH,
    headerStatLabelColWidth: LANDSCAPE_HEADER_STAT_LABEL_COL_WIDTH,
    title1: { y: title1Y, height: title1Height },
    title2: { y: title2Y, height: title2Height },
    subtitle: { y: subtitleY, height: subtitleHeight },
    eventDate: { y: eventDateY, height: eventDateHeight },
    headerLocation: { y: headerLocationY, height: headerLocationHeight },
    headerAgeRow: { y: headerAgeY, height: headerStatRowHeight },
    headerHeightRow: { y: headerHeightY, height: headerStatRowHeight },
    headerWeightRow: { y: headerWeightY, height: headerStatRowHeight },
    headerTeamRow: { y: headerTeamY, height: headerStatRowHeight },
  };
}

/** Posição do bloco ITAPIPOCA / FIGHT / 2ª EDIÇÃO dentro da moldura dourada. */
export const LANDSCAPE_TITLE_LAYOUT = computeLandscapeHeaderLayout();

export function landscapeTitleBlockX(canvasWidth = FIGHT_CARD_LANDSCAPE.canvasWidth): number {
  return (canvasWidth - LANDSCAPE_TITLE_LAYOUT.blockWidth) / 2;
}

export function landscapeEventDateBlockX(canvasWidth = FIGHT_CARD_LANDSCAPE.canvasWidth): number {
  const w = LANDSCAPE_TITLE_LAYOUT.eventDateBlockWidth;
  return (canvasWidth - w) / 2;
}

export function landscapeHeaderStatBlockX(canvasWidth = FIGHT_CARD_LANDSCAPE.canvasWidth): number {
  const w = LANDSCAPE_TITLE_LAYOUT.headerStatBlockWidth;
  return (canvasWidth - w) / 2;
}

export function landscapeHeaderStatColumnX(
  column: 0 | 1 | 2,
  canvasWidth = FIGHT_CARD_LANDSCAPE.canvasWidth,
): number {
  const blockX = landscapeHeaderStatBlockX(canvasWidth);
  const valueW = LANDSCAPE_TITLE_LAYOUT.headerStatValueColWidth;
  const labelW = LANDSCAPE_TITLE_LAYOUT.headerStatLabelColWidth;
  const gap = LANDSCAPE_HEADER_STAT_INNER_GAP;
  if (column === 0) return blockX;
  if (column === 1) return blockX + valueW + gap;
  return blockX + valueW + gap + labelW + gap;
}

export function landscapeHeaderStatColumnWidth(column: 0 | 1 | 2): number {
  return column === 1
    ? LANDSCAPE_TITLE_LAYOUT.headerStatLabelColWidth
    : LANDSCAPE_TITLE_LAYOUT.headerStatValueColWidth;
}

/** @deprecated Use landscapeHeaderStatBlockX */
export const landscapeHeaderAgeBlockX = landscapeHeaderStatBlockX;

/** @deprecated Use landscapeHeaderStatColumnX */
export const landscapeHeaderAgeColumnX = landscapeHeaderStatColumnX;

/** @deprecated Use landscapeHeaderStatColumnWidth */
export const landscapeHeaderAgeColumnWidth = landscapeHeaderStatColumnWidth;

function landscapeHeaderStatTextElement(
  id: string,
  column: 0 | 1 | 2,
  row: { y: number; height: number },
  kind: "label" | "value",
  zIndex: number,
): FightCardKonvaElement {
  const { label, value, fontStyle } = LANDSCAPE_HEADER_STAT_TYPOGRAPHY;
  const line = kind === "label" ? label : value;
  return {
    id,
    type: "text",
    x: landscapeHeaderStatColumnX(column),
    y: row.y,
    width: landscapeHeaderStatColumnWidth(column),
    height: row.height,
    fontSize: line.fontSize,
    fill: line.fill,
    fontStyle,
    align: "center",
    zIndex,
    draggable: false,
  };
}

let landscapeTomorrowFontInjected = false;
let landscapeNorwesterFontInjected = false;

export function injectLandscapeTomorrowFont() {
  if (landscapeTomorrowFontInjected || typeof document === "undefined") return;
  landscapeTomorrowFontInjected = true;
  if (document.getElementById("fightcard-landscape-tomorrow")) return;
  const link = document.createElement("link");
  link.id = "fightcard-landscape-tomorrow";
  link.rel = "stylesheet";
  link.href = "https://fonts.googleapis.com/css2?family=Tomorrow:ital,wght@1,700&display=swap";
  document.head.appendChild(link);
}

export function injectLandscapeNorwesterFont() {
  if (landscapeNorwesterFontInjected || typeof document === "undefined") return;
  landscapeNorwesterFontInjected = true;
  if (document.getElementById("fightcard-landscape-norwester")) return;
  const style = document.createElement("style");
  style.id = "fightcard-landscape-norwester";
  style.textContent = `
@font-face {
  font-family: "Norwester";
  font-style: normal;
  font-display: swap;
  font-weight: 400;
  src: url("https://cdn.jsdelivr.net/fontsource/fonts/norwester@latest/latin-400-normal.woff2") format("woff2"),
       url("https://cdn.jsdelivr.net/fontsource/fonts/norwester@latest/latin-400-normal.woff") format("woff");
}`;
  document.head.appendChild(style);
}

export async function preloadLandscapeTitleFonts() {
  injectLandscapeTomorrowFont();
  injectLandscapeNorwesterFont();
  if (!document?.fonts?.load) return;
  const { cityLine, fightLine } = LANDSCAPE_TITLE_TYPOGRAPHY;
  const { line } = LANDSCAPE_SUBTITLE_TYPOGRAPHY;
  try {
    await Promise.all([
      document.fonts.load(
        `${LANDSCAPE_TITLE_TYPOGRAPHY.fontStyle} ${cityLine.fontSize}px Tomorrow`,
      ),
      document.fonts.load(
        `${LANDSCAPE_TITLE_TYPOGRAPHY.fontStyle} ${fightLine.fontSize}px Tomorrow`,
      ),
      document.fonts.load(`${line.fontSize}px Norwester`),
      document.fonts.load(`${LANDSCAPE_EVENT_DATE_TYPOGRAPHY.line.fontSize}px Norwester`),
      document.fonts.load(`${LANDSCAPE_HEADER_LOCATION_TYPOGRAPHY.line.fontSize}px Norwester`),
      document.fonts.load(`${LANDSCAPE_HEADER_STAT_TYPOGRAPHY.label.fontSize}px Norwester`),
      document.fonts.load(`${LANDSCAPE_HEADER_STAT_TYPOGRAPHY.value.fontSize}px Norwester`),
      document.fonts.load(`${LANDSCAPE_FIGHTER_NAME_TYPOGRAPHY.fontSize}px Norwester`),
    ]);
    await document.fonts.ready;
  } catch {
    // fallback silencioso
  }
}

export function applyLandscapeTitleTypography(
  elements: FightCardKonvaElement[],
): FightCardKonvaElement[] {
  const { cityLine, fightLine, fontStyle } = LANDSCAPE_TITLE_TYPOGRAPHY;
  const { line, fontStyle: subtitleFontStyle } = LANDSCAPE_SUBTITLE_TYPOGRAPHY;
  const { line: eventDateLine, fontStyle: eventDateFontStyle } = LANDSCAPE_EVENT_DATE_TYPOGRAPHY;
  const { line: headerLocationLine, fontStyle: headerLocationFontStyle } =
    LANDSCAPE_HEADER_LOCATION_TYPOGRAPHY;
  const blockX = landscapeTitleBlockX();
  const eventDateBlockX = landscapeEventDateBlockX();
  const {
    blockWidth,
    eventDateBlockWidth,
    title1,
    title2,
    subtitle,
    eventDate,
    headerLocation,
    headerAgeRow,
    headerHeightRow,
    headerWeightRow,
    headerTeamRow,
  } = LANDSCAPE_TITLE_LAYOUT;

  const statRowIds = new Set([
    "headerAgeA",
    "headerAgeLabel",
    "headerAgeB",
    "headerHeightA",
    "headerHeightLabel",
    "headerHeightB",
    "headerWeightA",
    "headerWeightLabel",
    "headerWeightB",
    "headerTeamA",
    "headerTeamLabel",
    "headerTeamB",
  ]);
  const statRowConfig: Record<
    string,
    { column: 0 | 1 | 2; row: { y: number; height: number }; kind: "label" | "value" }
  > = {
    headerAgeA: { column: 0, row: headerAgeRow, kind: "value" },
    headerAgeLabel: { column: 1, row: headerAgeRow, kind: "label" },
    headerAgeB: { column: 2, row: headerAgeRow, kind: "value" },
    headerHeightA: { column: 0, row: headerHeightRow, kind: "value" },
    headerHeightLabel: { column: 1, row: headerHeightRow, kind: "label" },
    headerHeightB: { column: 2, row: headerHeightRow, kind: "value" },
    headerWeightA: { column: 0, row: headerWeightRow, kind: "value" },
    headerWeightLabel: { column: 1, row: headerWeightRow, kind: "label" },
    headerWeightB: { column: 2, row: headerWeightRow, kind: "value" },
    headerTeamA: { column: 0, row: headerTeamRow, kind: "value" },
    headerTeamLabel: { column: 1, row: headerTeamRow, kind: "label" },
    headerTeamB: { column: 2, row: headerTeamRow, kind: "value" },
  };
  const mapped = elements.map((e) => {
    if (e.id === "title1") {
      return {
        ...e,
        x: blockX,
        y: title1.y,
        width: blockWidth,
        height: title1.height,
        fontSize: cityLine.fontSize,
        fill: cityLine.fill,
        fontStyle,
        align: "center" as const,
        draggable: false,
      };
    }
    if (e.id === "title2") {
      return {
        ...e,
        x: blockX,
        y: title2.y,
        width: blockWidth,
        height: title2.height,
        fontSize: fightLine.fontSize,
        fill: fightLine.fill,
        fontStyle,
        align: "center" as const,
        draggable: false,
      };
    }
    if (e.id === "subtitle") {
      return {
        ...e,
        x: blockX,
        y: subtitle.y,
        width: blockWidth,
        height: subtitle.height,
        fontSize: line.fontSize,
        fill: line.fill,
        fontStyle: subtitleFontStyle,
        align: "center" as const,
        draggable: false,
      };
    }
    if (e.id === "headerDate") {
      return {
        ...e,
        type: "text" as const,
        x: eventDateBlockX,
        y: eventDate.y,
        width: eventDateBlockWidth,
        height: eventDate.height,
        fontSize: eventDateLine.fontSize,
        fill: eventDateLine.fill,
        fontStyle: eventDateFontStyle,
        letterSpacing: LANDSCAPE_EVENT_DATE_TYPOGRAPHY.letterSpacing,
        align: "center" as const,
        draggable: false,
      };
    }
    if (e.id === "headerLocation") {
      return {
        ...e,
        type: "text" as const,
        x: eventDateBlockX,
        y: headerLocation.y,
        width: eventDateBlockWidth,
        height: headerLocation.height,
        fontSize: headerLocationLine.fontSize,
        fill: headerLocationLine.fill,
        fontStyle: headerLocationFontStyle,
        align: "center" as const,
        draggable: false,
      };
    }
    if (statRowIds.has(e.id)) {
      const cfg = statRowConfig[e.id];
      return {
        ...e,
        ...landscapeHeaderStatTextElement(e.id, cfg.column, cfg.row, cfg.kind, e.zIndex ?? 77),
        type: "text" as const,
        draggable: false,
      };
    }
    return e;
  });

  const extras: FightCardKonvaElement[] = [];
  if (!mapped.some((e) => e.id === "headerDate")) {
    extras.push({
      id: "headerDate",
      type: "text",
      x: eventDateBlockX,
      y: eventDate.y,
      width: eventDateBlockWidth,
      height: eventDate.height,
      fontSize: eventDateLine.fontSize,
      fill: eventDateLine.fill,
      fontStyle: eventDateFontStyle,
      letterSpacing: LANDSCAPE_EVENT_DATE_TYPOGRAPHY.letterSpacing,
      align: "center",
      zIndex: 75,
      draggable: false,
    });
  }
  if (!mapped.some((e) => e.id === "headerLocation")) {
    extras.push({
      id: "headerLocation",
      type: "text",
      x: eventDateBlockX,
      y: headerLocation.y,
      width: eventDateBlockWidth,
      height: headerLocation.height,
      fontSize: headerLocationLine.fontSize,
      fill: headerLocationLine.fill,
      fontStyle: headerLocationFontStyle,
      align: "center",
      zIndex: 76,
      draggable: false,
    });
  }
  for (const [id, cfg] of Object.entries(statRowConfig)) {
    if (cfg.kind === "label") continue;
    if (mapped.some((e) => e.id === id)) continue;
    extras.push(landscapeHeaderStatTextElement(id, cfg.column, cfg.row, cfg.kind, 77));
  }
  return extras.length ? [...mapped, ...extras] : mapped;
}

function publicAssetUrl(publicPath: string, baseUrl = "/"): string {
  const base = baseUrl.endsWith("/") ? baseUrl : `${baseUrl}/`;
  const segments = publicPath.split("/").map((s) => encodeURIComponent(s));
  return `${base}${segments.join("/")}`;
}

export function getLandscapeBackgroundUrl(baseUrl = "/"): string {
  return publicAssetUrl(FIGHT_CARD_LANDSCAPE.backgroundPublicPath, baseUrl);
}

/** Remove imagens/overlays duplicados — o fundo.png já inclui moldura, VS e rótulos. */
export function sanitizeLandscapeElements(
  elements: FightCardKonvaElement[],
): FightCardKonvaElement[] {
  const bakedStatLabelIds = new Set([
    "headerAgeLabel",
    "headerHeightLabel",
    "headerWeightLabel",
    "headerTeamLabel",
  ]);
  return elements.filter(
    (e) =>
      e.id === "photoA" ||
      e.id === "photoB" ||
      (e.type !== "photo" &&
        e.type !== "logo" &&
        e.type !== "sponsors" &&
        e.id !== "logo" &&
        e.id !== "vs" &&
        !bakedStatLabelIds.has(e.id)),
  );
}

export function computeLandscapePreviewLayout(previewWidth: number) {
  const previewW = Math.max(
    240,
    Math.min(FIGHT_CARD_LANDSCAPE.canvasWidth, Math.floor(previewWidth)),
  );
  const previewH = Math.round(
    previewW * (FIGHT_CARD_LANDSCAPE.canvasHeight / FIGHT_CARD_LANDSCAPE.canvasWidth),
  );
  const scale = previewW / FIGHT_CARD_LANDSCAPE.canvasWidth;
  return {
    canvasWidth: FIGHT_CARD_LANDSCAPE.canvasWidth,
    canvasHeight: FIGHT_CARD_LANDSCAPE.canvasHeight,
    previewW,
    previewH,
    scale,
  };
}

export function getLandscapePreviewLayout() {
  return computeLandscapePreviewLayout(FIGHT_CARD_LANDSCAPE.maxPreviewWidth);
}

function normalizeElementZIndex(elements: FightCardKonvaElement[]) {
  return sortElementsByZIndex(elements).map((e, i) => ({
    ...e,
    zIndex: (i + 1) * 10,
  }));
}

function normalizeFighterNameElements(elements: FightCardKonvaElement[]) {
  return elements.map((e) => {
    if (e.id !== "nameA" && e.id !== "nameB") return e;
    return {
      ...e,
      type: "fighterName" as const,
      height: LANDSCAPE_FIGHTER_LAYOUT.nameHeight,
      width: LANDSCAPE_FIGHTER_LAYOUT.nameWidth,
      fontSize: LANDSCAPE_FIGHTER_NAME_TYPOGRAPHY.fontSize,
      fontFamily: LANDSCAPE_FIGHTER_NAME_TYPOGRAPHY.fontFamily,
      fontStyle: LANDSCAPE_FIGHTER_NAME_TYPOGRAPHY.fontStyle,
      fill: LANDSCAPE_FIGHTER_NAME_TYPOGRAPHY.fill,
      align: "center" as const,
      draggable: false,
    };
  });
}

/** Posiciona fotos e nomes dos lutadores no card paisagem. */
export function alignLandscapeFighterNames(
  elements: FightCardKonvaElement[],
): FightCardKonvaElement[] {
  const nameA = landscapeBottomNameRect("nameA");
  const nameB = landscapeBottomNameRect("nameB");

  return elements.map((e) => {
    if (e.id === "nameA") {
      return { ...e, ...nameA, draggable: false };
    }
    if (e.id === "nameB") {
      return { ...e, ...nameB, draggable: false };
    }
    if (e.id === "photoA") {
      return { ...e, ...landscapeBottomPhotoRect(nameA) };
    }
    if (e.id === "photoB") {
      return { ...e, ...landscapeBottomPhotoRect(nameB) };
    }
    return e;
  });
}

function landscapeFooterElements(hasLocation: boolean): FightCardKonvaElement[] {
  const y = 628;
  const cellH = Math.min(FOOTER_CELL_H, 78);
  const items: FightCardKonvaElement[] = [
    {
      id: "footerDate",
      type: "footerDate",
      x: 40,
      y,
      width: FOOTER_CELL_W,
      height: cellH,
      zIndex: 100,
      draggable: true,
    },
    {
      id: "footerTime",
      type: "footerTime",
      x: 380,
      y,
      width: FOOTER_CELL_W,
      height: cellH,
      zIndex: 110,
      draggable: true,
    },
  ];
  if (hasLocation) {
    items.push({
      id: "footerLocation",
      type: "footerLocation",
      x: 720,
      y,
      width: FOOTER_CELL_W,
      height: cellH,
      zIndex: 120,
      draggable: true,
    });
  }
  return items;
}

/** Layout padrão do card paisagem (1274×718). */
export function getLandscapeDefaultElements(
  eventLocation?: string | null,
): FightCardKonvaElement[] {
  const w = FIGHT_CARD_LANDSCAPE.canvasWidth;
  const hasLocation = Boolean((eventLocation ?? "").trim());
  const { nameWidth: nameW, nameHeight: nameH, nameFontSize } = LANDSCAPE_FIGHTER_LAYOUT;
  const titleX = landscapeTitleBlockX(w);
  const eventDateX = landscapeEventDateBlockX(w);
  const {
    blockWidth,
    eventDateBlockWidth,
    title1,
    title2,
    subtitle,
    eventDate,
    headerLocation,
    headerAgeRow,
    headerHeightRow,
    headerWeightRow,
    headerTeamRow,
  } = LANDSCAPE_TITLE_LAYOUT;

  return normalizeFighterNameElements(
    sanitizeLandscapeElements(
      alignLandscapeFighterNames(
        applyLandscapeTitleTypography(
          normalizeElementZIndex([
            landscapeFighterPhotoElement("photoA", 10),
            landscapeFighterPhotoElement("photoB", 20),
            {
              id: "title1",
              type: "text",
              x: titleX,
              y: title1.y,
              width: blockWidth,
              height: title1.height,
              zIndex: 50,
              draggable: false,
              fontSize: LANDSCAPE_TITLE_TYPOGRAPHY.cityLine.fontSize,
              fill: LANDSCAPE_TITLE_TYPOGRAPHY.cityLine.fill,
              fontStyle: LANDSCAPE_TITLE_TYPOGRAPHY.fontStyle,
              align: "center",
            },
            {
              id: "title2",
              type: "text",
              x: titleX,
              y: title2.y,
              width: blockWidth,
              height: title2.height,
              zIndex: 60,
              draggable: false,
              fontSize: LANDSCAPE_TITLE_TYPOGRAPHY.fightLine.fontSize,
              fill: LANDSCAPE_TITLE_TYPOGRAPHY.fightLine.fill,
              fontStyle: LANDSCAPE_TITLE_TYPOGRAPHY.fontStyle,
              align: "center",
            },
            {
              id: "subtitle",
              type: "text",
              x: titleX,
              y: subtitle.y,
              width: blockWidth,
              height: subtitle.height,
              zIndex: 70,
              draggable: false,
              fontSize: LANDSCAPE_SUBTITLE_TYPOGRAPHY.line.fontSize,
              fill: LANDSCAPE_SUBTITLE_TYPOGRAPHY.line.fill,
              fontStyle: LANDSCAPE_SUBTITLE_TYPOGRAPHY.fontStyle,
              align: "center",
            },
            {
              id: "headerDate",
              type: "text",
              x: eventDateX,
              y: eventDate.y,
              width: eventDateBlockWidth,
              height: eventDate.height,
              zIndex: 75,
              draggable: false,
              fontSize: LANDSCAPE_EVENT_DATE_TYPOGRAPHY.line.fontSize,
              fill: LANDSCAPE_EVENT_DATE_TYPOGRAPHY.line.fill,
              fontStyle: LANDSCAPE_EVENT_DATE_TYPOGRAPHY.fontStyle,
              letterSpacing: LANDSCAPE_EVENT_DATE_TYPOGRAPHY.letterSpacing,
              align: "center",
            },
            {
              id: "headerLocation",
              type: "text",
              x: eventDateX,
              y: headerLocation.y,
              width: eventDateBlockWidth,
              height: headerLocation.height,
              zIndex: 76,
              draggable: false,
              fontSize: LANDSCAPE_HEADER_LOCATION_TYPOGRAPHY.line.fontSize,
              fill: LANDSCAPE_HEADER_LOCATION_TYPOGRAPHY.line.fill,
              fontStyle: LANDSCAPE_HEADER_LOCATION_TYPOGRAPHY.fontStyle,
              align: "center",
            },
            landscapeHeaderStatTextElement("headerAgeA", 0, headerAgeRow, "value", 77),
            landscapeHeaderStatTextElement("headerAgeB", 2, headerAgeRow, "value", 77),
            landscapeHeaderStatTextElement("headerHeightA", 0, headerHeightRow, "value", 77),
            landscapeHeaderStatTextElement("headerHeightB", 2, headerHeightRow, "value", 77),
            landscapeHeaderStatTextElement("headerWeightA", 0, headerWeightRow, "value", 77),
            landscapeHeaderStatTextElement("headerWeightB", 2, headerWeightRow, "value", 77),
            landscapeHeaderStatTextElement("headerTeamA", 0, headerTeamRow, "value", 77),
            landscapeHeaderStatTextElement("headerTeamB", 2, headerTeamRow, "value", 77),
            {
              id: "nameA",
              type: "fighterName",
              x: 0,
              y: 0,
              width: nameW,
              height: nameH,
              zIndex: 80,
              draggable: false,
              fontSize: nameFontSize,
              align: "center",
            },
            {
              id: "nameB",
              type: "fighterName",
              x: 0,
              y: 0,
              width: nameW,
              height: nameH,
              zIndex: 90,
              draggable: false,
              fontSize: nameFontSize,
              align: "center",
            },
            ...landscapeFooterElements(hasLocation),
          ]),
        ),
      ),
    ),
  );
}
