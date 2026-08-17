import QRCodeLib from "qrcode";
import { PDFDocument, StandardFonts, rgb, type PDFFont, type RGB } from "pdf-lib";

const A4_WIDTH = 595.28;
const A4_HEIGHT = 841.89;
const A3_WIDTH = 841.89;
const A3_HEIGHT = 1190.55;
const MARGIN_X = 48;

export type PosterPageSize = "A4" | "A3";
const PRINT_MARGIN_BOTTOM = 56;
/** Fundo fixo servido em public/ (Vite). */
const PDF_BACKGROUND_URL = "/fundo%20pdf.png";
const FIGHTFLOW_LOGO_3D_URL = "/logo3d.png";

export const DEFAULT_SUBTITLE = "Cadastro oficial de alunos";
const QR_INSTRUCTION = "Aponte a camera do celular e faça seu cadastro";
const MINOR_NOTICE = "Se o aluno for menor de idade, o cadastro deve ser feito pelo responsavel.";

const BENEFIT_ITEMS = [
  { label: "Cadastro rapido", icon: "register" as const },
  { label: "Pagamento via Pix", icon: "pix" as const },
  { label: "Tudo organizado", icon: "organized" as const },
];

/** URL utilizável no PDF (http(s), data URL ou URL assinada do storage). */
export function resolveCtLogoUrl(options: {
  logo?: string | null;
  logoUrl?: string | null;
  storageUrl?: string | null;
}): string | undefined {
  for (const raw of [options.logoUrl, options.logo, options.storageUrl]) {
    const trimmed = raw?.trim();
    if (!trimmed) continue;
    if (
      trimmed.startsWith("http://") ||
      trimmed.startsWith("https://") ||
      trimmed.startsWith("data:image/")
    ) {
      return trimmed;
    }
  }
  return undefined;
}

/** Strip accents for StandardFonts (WinAnsi) compatibility. */
function toPdfSafeText(text: string) {
  return text.normalize("NFD").replace(/[\u0300-\u036f]/g, "");
}

/** Human-readable academy name for print (title case, Unidade prefix, etc.). */
export function formatCtDisplayName(raw: string): string {
  const trimmed = raw.trim();
  if (!trimmed) return "Sua academia";

  const normalized = trimmed.replace(/[-_]+/g, " ").replace(/\s+/g, " ").trim();

  if (/\s/.test(normalized)) {
    return normalized
      .split(" ")
      .map((word) => {
        const lower = word.toLowerCase();
        if (lower === "unidade") return "Unidade";
        if (["de", "da", "do", "dos", "das", "e"].includes(lower)) return lower;
        return lower.charAt(0).toUpperCase() + lower.slice(1);
      })
      .join(" ");
  }

  if (/[a-z][A-Z]/.test(normalized)) {
    const spaced = normalized.replace(/([a-z])([A-Z])/g, "$1 $2");
    return formatCtDisplayName(spaced);
  }

  const lower = normalized.toLowerCase();
  if (lower.startsWith("unidade") && lower.length > 2) {
    const rest = lower.slice(2);
    const restFormatted = rest.charAt(0).toUpperCase() + rest.slice(1);
    return `Unidade ${restFormatted}`;
  }

  return normalized.charAt(0).toUpperCase() + normalized.slice(1).toLowerCase();
}

function parseHexColor(hex?: string): RGB | null {
  if (!hex?.trim()) return null;
  const normalized = hex.trim().replace(/^#/, "");
  if (!/^[0-9a-fA-F]{6}$/.test(normalized)) return null;
  const r = parseInt(normalized.slice(0, 2), 16) / 255;
  const g = parseInt(normalized.slice(2, 4), 16) / 255;
  const b = parseInt(normalized.slice(4, 6), 16) / 255;
  return rgb(r, g, b);
}

function accentHexFromParams(primaryColor?: string): string {
  const raw = primaryColor?.trim() ?? "";
  const normalized = raw.replace(/^#/, "");
  if (/^[0-9a-fA-F]{6}$/.test(normalized)) {
    return `#${normalized}`;
  }
  return "#f97316";
}

function canvasRoundRect(
  ctx: CanvasRenderingContext2D,
  x: number,
  y: number,
  w: number,
  h: number,
  r: number,
) {
  const radius = Math.min(r, w / 2, h / 2);
  ctx.beginPath();
  ctx.moveTo(x + radius, y);
  ctx.lineTo(x + w - radius, y);
  ctx.quadraticCurveTo(x + w, y, x + w, y + radius);
  ctx.lineTo(x + w, y + h - radius);
  ctx.quadraticCurveTo(x + w, y + h, x + w - radius, y + h);
  ctx.lineTo(x + radius, y + h);
  ctx.quadraticCurveTo(x, y + h, x, y + h - radius);
  ctx.lineTo(x, y + radius);
  ctx.quadraticCurveTo(x, y, x + radius, y);
  ctx.closePath();
}

/** Moldura do QR (branco + borda laranja + glow) renderizada em canvas para o PDF. */
async function renderQrCardFramePng(
  cardW: number,
  cardH: number,
  accentHex: string,
  glowPad: number,
  layoutScale = 1,
): Promise<ArrayBuffer | null> {
  const dpr = 2;
  const canvasW = Math.ceil((cardW + glowPad * 2) * dpr);
  const canvasH = Math.ceil((cardH + glowPad * 2) * dpr);
  const canvas = document.createElement("canvas");
  canvas.width = canvasW;
  canvas.height = canvasH;
  const ctx = canvas.getContext("2d");
  if (!ctx) return null;

  ctx.scale(dpr, dpr);
  const ox = glowPad;
  const oy = glowPad;
  const radius = 14 * layoutScale;

  const glowLayers = [
    { expand: 12, alpha: 0.1 },
    { expand: 8, alpha: 0.16 },
    { expand: 5, alpha: 0.24 },
    { expand: 2, alpha: 0.38 },
  ];

  for (const layer of glowLayers) {
    ctx.fillStyle = accentHex;
    ctx.globalAlpha = layer.alpha;
    canvasRoundRect(
      ctx,
      ox - layer.expand,
      oy - layer.expand,
      cardW + layer.expand * 2,
      cardH + layer.expand * 2,
      radius + layer.expand * 0.35,
    );
    ctx.fill();
  }

  ctx.globalAlpha = 1;
  ctx.fillStyle = "#ffffff";
  canvasRoundRect(ctx, ox, oy, cardW, cardH, radius);
  ctx.fill();

  ctx.strokeStyle = accentHex;
  ctx.lineWidth = 3 * layoutScale;
  ctx.globalAlpha = 1;
  canvasRoundRect(ctx, ox, oy, cardW, cardH, radius);
  ctx.stroke();

  const blob = await new Promise<Blob | null>((resolve) => {
    canvas.toBlob((b) => resolve(b), "image/png");
  });
  if (!blob) return null;
  return blob.arrayBuffer();
}

function wrapTextToLines(text: string, font: PDFFont, size: number, maxWidth: number): string[] {
  const words = text.split(/\s+/).filter(Boolean);
  if (words.length === 0) return [];

  const lines: string[] = [];
  let current = words[0];

  for (let i = 1; i < words.length; i++) {
    const candidate = `${current} ${words[i]}`;
    if (font.widthOfTextAtSize(candidate, size) <= maxWidth) {
      current = candidate;
    } else {
      lines.push(current);
      current = words[i];
    }
  }
  lines.push(current);
  return lines;
}

async function drawFullPageCoverImage(
  page: ReturnType<PDFDocument["addPage"]>,
  doc: PDFDocument,
  width: number,
  height: number,
  imageUrl: string,
): Promise<boolean> {
  const imageData = await loadImageBytes(imageUrl);
  if (!imageData) return false;

  try {
    const embedded = imageData.isPng
      ? await doc.embedPng(imageData.bytes)
      : await doc.embedJpg(imageData.bytes);
    const scale = Math.max(width / embedded.width, height / embedded.height);
    const drawWidth = embedded.width * scale;
    const drawHeight = embedded.height * scale;
    const x = (width - drawWidth) / 2;
    const y = (height - drawHeight) / 2;
    page.drawImage(embedded, { x, y, width: drawWidth, height: drawHeight });
    return true;
  } catch {
    return false;
  }
}

function parseDataImageUrl(url: string): { bytes: ArrayBuffer; isPng: boolean } | null {
  const match = /^data:image\/(png|jpe?g);base64,(.+)$/i.exec(url);
  if (!match) return null;
  try {
    const binary = atob(match[2]);
    const bytes = new Uint8Array(binary.length);
    for (let i = 0; i < binary.length; i++) {
      bytes[i] = binary.charCodeAt(i);
    }
    return {
      bytes: bytes.buffer,
      isPng: match[1].toLowerCase() === "png",
    };
  } catch {
    return null;
  }
}

async function loadImageBytes(url: string): Promise<{ bytes: ArrayBuffer; isPng: boolean } | null> {
  try {
    if (url.startsWith("data:image/")) {
      return parseDataImageUrl(url);
    }

    const response = await fetch(url);
    if (!response.ok) return null;
    const contentType = response.headers.get("content-type") ?? "";
    const bytes = await response.arrayBuffer();
    const isPng =
      contentType.includes("png") ||
      url.toLowerCase().includes(".png") ||
      (bytes.byteLength > 4 && new Uint8Array(bytes)[0] === 0x89);
    return { bytes, isPng };
  } catch {
    return null;
  }
}

function detectImageFormat(bytes: Uint8Array): "png" | "jpeg" | "webp" | "svg" | "unknown" {
  if (bytes.length >= 4 && bytes[0] === 0x89 && bytes[1] === 0x50) return "png";
  if (bytes.length >= 2 && bytes[0] === 0xff && bytes[1] === 0xd8) return "jpeg";
  if (
    bytes.length >= 12 &&
    bytes[0] === 0x52 &&
    bytes[1] === 0x49 &&
    bytes[2] === 0x46 &&
    bytes[3] === 0x46
  ) {
    return "webp";
  }
  const head = new TextDecoder().decode(bytes.slice(0, Math.min(bytes.length, 256))).trim();
  if (head.startsWith("<svg") || head.startsWith("<?xml")) return "svg";
  return "unknown";
}

async function rasterizeImageBlob(
  blob: Blob,
): Promise<{ bytes: ArrayBuffer; isPng: boolean } | null> {
  const objectUrl = URL.createObjectURL(blob);
  try {
    return await new Promise((resolve) => {
      const img = new Image();
      img.onload = () => {
        const maxSide = 800;
        const scale = Math.min(1, maxSide / Math.max(img.naturalWidth, img.naturalHeight, 1));
        const w = Math.max(1, Math.round(img.naturalWidth * scale));
        const h = Math.max(1, Math.round(img.naturalHeight * scale));
        const canvas = document.createElement("canvas");
        canvas.width = w;
        canvas.height = h;
        const ctx = canvas.getContext("2d");
        if (!ctx) {
          resolve(null);
          return;
        }
        ctx.drawImage(img, 0, 0, w, h);
        canvas.toBlob((pngBlob) => {
          if (!pngBlob) {
            resolve(null);
            return;
          }
          void pngBlob.arrayBuffer().then((buf) => resolve({ bytes: buf, isPng: true }));
        }, "image/png");
      };
      img.onerror = () => resolve(null);
      img.src = objectUrl;
    });
  } finally {
    URL.revokeObjectURL(objectUrl);
  }
}

/** Carrega imagem em formato compatível com pdf-lib (inclui WebP e SVG). */
async function loadEmbeddableImageBytes(
  url: string,
): Promise<{ bytes: ArrayBuffer; isPng: boolean } | null> {
  if (url.startsWith("data:image/")) {
    const parsed = parseDataImageUrl(url);
    if (parsed) return parsed;
    try {
      const response = await fetch(url);
      if (!response.ok) return null;
      return rasterizeImageBlob(await response.blob());
    } catch {
      return null;
    }
  }

  try {
    const response = await fetch(url);
    if (!response.ok) return null;
    const blob = await response.blob();
    const bytes = await blob.arrayBuffer();
    const format = detectImageFormat(new Uint8Array(bytes));
    if (format === "png") return { bytes, isPng: true };
    if (format === "jpeg") return { bytes, isPng: false };
    return rasterizeImageBlob(blob);
  } catch {
    return null;
  }
}

type BenefitIconKind = (typeof BENEFIT_ITEMS)[number]["icon"];

function drawBenefitIcon(
  ctx: CanvasRenderingContext2D,
  kind: BenefitIconKind,
  cx: number,
  cy: number,
  size: number,
  color: string,
) {
  ctx.save();
  ctx.strokeStyle = color;
  ctx.fillStyle = color;
  ctx.lineWidth = Math.max(2, size * 0.065);
  ctx.lineCap = "round";
  ctx.lineJoin = "round";

  if (kind === "register") {
    const pw = size * 0.44;
    const ph = size * 0.74;
    const px = cx - pw / 2;
    const py = cy - ph / 2 + size * 0.04;
    canvasRoundRect(ctx, px, py, pw, ph, 5);
    ctx.stroke();
    ctx.beginPath();
    ctx.arc(cx, cy - size * 0.1, size * 0.1, 0, Math.PI * 2);
    ctx.stroke();
    ctx.beginPath();
    ctx.arc(cx, cy + size * 0.14, size * 0.15, Math.PI, 0);
    ctx.stroke();
  } else if (kind === "pix") {
    const d = size * 0.1;
    const gap = d * 1.65;
    const tiles: [number, number][] = [
      [0, -gap],
      [gap, 0],
      [0, gap],
      [-gap, 0],
    ];
    for (const [ox, oy] of tiles) {
      ctx.save();
      ctx.translate(cx + ox, cy + oy);
      ctx.rotate(Math.PI / 4);
      ctx.fillRect(-d, -d, d * 2, d * 2);
      ctx.restore();
    }
  } else {
    ctx.beginPath();
    ctx.arc(cx - size * 0.02, cy - size * 0.12, size * 0.11, 0, Math.PI * 2);
    ctx.stroke();
    ctx.beginPath();
    ctx.arc(cx - size * 0.02, cy + size * 0.2, size * 0.2, Math.PI, 0);
    ctx.stroke();
    const checkX = cx + size * 0.24;
    const checkY = cy + size * 0.2;
    ctx.beginPath();
    ctx.arc(checkX, checkY, size * 0.13, 0, Math.PI * 2);
    ctx.stroke();
    ctx.beginPath();
    ctx.moveTo(checkX - size * 0.05, checkY);
    ctx.lineTo(checkX - size * 0.01, checkY + size * 0.04);
    ctx.lineTo(checkX + size * 0.06, checkY - size * 0.05);
    ctx.stroke();
  }

  ctx.restore();
}

function loadHtmlImage(url: string): Promise<HTMLImageElement | null> {
  return new Promise((resolve) => {
    const img = new Image();
    img.crossOrigin = "anonymous";
    img.onload = () => resolve(img);
    img.onerror = () => resolve(null);
    img.src = url;
  });
}

function drawFightFlowMark(
  ctx: CanvasRenderingContext2D,
  x: number,
  y: number,
  h: number,
  color: string,
) {
  const w = h * 0.72;
  ctx.save();
  ctx.fillStyle = color;
  ctx.beginPath();
  ctx.moveTo(x, y);
  ctx.lineTo(x + w, y);
  ctx.lineTo(x + w * 0.38, y + h * 0.52);
  ctx.lineTo(x + w * 0.72, y + h * 0.52);
  ctx.lineTo(x + w * 0.72, y + h);
  ctx.lineTo(x, y + h);
  ctx.lineTo(x, y + h * 0.48);
  ctx.lineTo(x + w * 0.38, y + h * 0.48);
  ctx.closePath();
  ctx.fill();
  ctx.restore();
}

function drawFooterBrandFallback(
  ctx: CanvasRenderingContext2D,
  stripW: number,
  footerTop: number,
  accentHex: string,
  layoutScale = 1,
) {
  const markH = 22 * layoutScale;
  const markW = markH * 0.72;
  const flowText = "FitFlow";
  ctx.font = `bold italic ${17 * layoutScale}px Helvetica, Arial, sans-serif`;
  const flowW = ctx.measureText(flowText).width;
  const totalBrandW = markW + 8 * layoutScale + flowW;
  const brandX = (stripW - totalBrandW) / 2;
  const brandY = footerTop + 18 * layoutScale;

  drawFightFlowMark(ctx, brandX, brandY, markH, accentHex);
  ctx.fillStyle = "#ffffff";
  ctx.textAlign = "left";
  ctx.textBaseline = "alphabetic";
  ctx.fillText(flowText, brandX + markW + 8 * layoutScale, brandY + markH - 3 * layoutScale);

  const taglineParts = [
    { text: "Controle financeiro ", color: "#e8e8e8" },
    { text: "simples", color: accentHex },
    { text: " para Unidades", color: "#e8e8e8" },
  ];
  ctx.font = `500 ${9 * layoutScale}px Helvetica, Arial, sans-serif`;
  let tagX = (stripW - taglineParts.reduce((s, p) => s + ctx.measureText(p.text).width, 0)) / 2;
  const tagY = brandY + markH + 10 * layoutScale;
  for (const part of taglineParts) {
    ctx.fillStyle = part.color;
    ctx.fillText(part.text, tagX, tagY);
    tagX += ctx.measureText(part.text).width;
  }
}

function drawFooterDecorLine(ctx: CanvasRenderingContext2D, y: number, w: number, color: string) {
  const pad = 28;
  ctx.save();
  ctx.strokeStyle = color;
  ctx.lineWidth = 1.5;
  ctx.globalAlpha = 0.85;
  ctx.beginPath();
  ctx.moveTo(pad, y);
  ctx.lineTo(w - pad, y);
  ctx.stroke();
  ctx.beginPath();
  ctx.moveTo(pad, y);
  ctx.lineTo(pad + 14, y - 6);
  ctx.moveTo(pad, y);
  ctx.lineTo(pad + 10, y + 6);
  ctx.moveTo(w - pad, y);
  ctx.lineTo(w - pad - 14, y - 6);
  ctx.moveTo(w - pad, y);
  ctx.lineTo(w - pad - 10, y + 6);
  ctx.stroke();
  ctx.restore();
}

function wrapCanvasLabel(ctx: CanvasRenderingContext2D, text: string, maxW: number): string[] {
  const words = text.split(/\s+/).filter(Boolean);
  if (words.length === 0) return [];
  const lines: string[] = [];
  let line = words[0];
  for (let i = 1; i < words.length; i++) {
    const candidate = `${line} ${words[i]}`;
    if (ctx.measureText(candidate).width <= maxW) {
      line = candidate;
    } else {
      lines.push(line);
      line = words[i];
    }
  }
  lines.push(line);
  return lines;
}

/** Beneficios + rodape FitFlow (referencia visual da marca). */
async function renderPosterBottomSectionPng(
  stripW: number,
  accentHex: string,
  layoutScale = 1,
): Promise<ArrayBuffer | null> {
  const benefitsH = 108 * layoutScale;
  const footerH = 94 * layoutScale;
  const stripH = benefitsH + footerH;
  const dpr = 2;
  const canvas = document.createElement("canvas");
  canvas.width = Math.ceil(stripW * dpr);
  canvas.height = Math.ceil(stripH * dpr);
  const ctx = canvas.getContext("2d");
  if (!ctx) return null;

  const logoImg = await loadHtmlImage(FIGHTFLOW_LOGO_3D_URL);

  ctx.scale(dpr, dpr);
  const colW = stripW / BENEFIT_ITEMS.length;

  for (let i = 1; i < BENEFIT_ITEMS.length; i++) {
    const x = colW * i;
    ctx.strokeStyle = accentHex;
    ctx.globalAlpha = 0.35;
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.moveTo(x, 12 * layoutScale);
    ctx.lineTo(x, benefitsH - 14 * layoutScale);
    ctx.stroke();
    ctx.globalAlpha = 1;
  }

  for (let i = 0; i < BENEFIT_ITEMS.length; i++) {
    const item = BENEFIT_ITEMS[i];
    const cx = colW * i + colW / 2;
    const iconY = 36 * layoutScale;
    drawBenefitIcon(ctx, item.icon, cx, iconY, 52 * layoutScale, accentHex);

    ctx.fillStyle = "#ffffff";
    ctx.font = `600 ${12.5 * layoutScale}px Helvetica, Arial, sans-serif`;
    ctx.textAlign = "center";
    ctx.textBaseline = "top";
    const lines = wrapCanvasLabel(ctx, item.label, colW - 14 * layoutScale);
    let textY = 68 * layoutScale;
    for (const textLine of lines.slice(0, 2)) {
      ctx.fillText(textLine, cx, textY);
      textY += 14 * layoutScale;
    }
  }

  const footerTop = benefitsH;
  drawFooterDecorLine(ctx, footerTop + 6 * layoutScale, stripW, accentHex);

  const logoAreaTop = footerTop + 24 * layoutScale;
  const maxLogoW = stripW - 48 * layoutScale;
  const maxLogoH = 64 * layoutScale;

  if (logoImg && logoImg.naturalWidth > 0) {
    const aspect = logoImg.naturalWidth / logoImg.naturalHeight;
    let logoW = maxLogoW;
    let logoH = logoW / aspect;
    if (logoH > maxLogoH) {
      logoH = maxLogoH;
      logoW = logoH * aspect;
    }
    ctx.drawImage(logoImg, (stripW - logoW) / 2, logoAreaTop, logoW, logoH);
  } else {
    drawFooterBrandFallback(ctx, stripW, footerTop, accentHex, layoutScale);
  }

  const blob = await new Promise<Blob | null>((resolve) => {
    canvas.toBlob((b) => resolve(b), "image/png");
  });
  if (!blob) return null;
  return blob.arrayBuffer();
}

function drawCenteredLines(
  page: ReturnType<PDFDocument["addPage"]>,
  lines: string[],
  options: {
    font: PDFFont;
    size: number;
    color: RGB;
    topY: number;
    lineHeight: number;
    pageWidth: number;
  },
) {
  const { font, size, color, topY, lineHeight, pageWidth } = options;
  let y = topY;

  for (const line of lines) {
    const lineWidth = font.widthOfTextAtSize(line, size);
    page.drawText(line, {
      x: (pageWidth - lineWidth) / 2,
      y: y - size,
      size,
      font,
      color,
    });
    y -= lineHeight;
  }
}

export async function generateStudentPortalPosterPdf(params: {
  url: string;
  ctName: string;
  subtitle?: string;
  logoUrl?: string;
  primaryColor?: string;
  pageSize?: PosterPageSize;
}) {
  const pageSize = params.pageSize ?? "A4";
  const pageWidth = pageSize === "A3" ? A3_WIDTH : A4_WIDTH;
  const pageHeight = pageSize === "A3" ? A3_HEIGHT : A4_HEIGHT;

  const doc = await PDFDocument.create();
  const page = doc.addPage([pageWidth, pageHeight]);
  const { width, height } = page.getSize();
  const s = height / A4_HEIGHT;
  const marginX = MARGIN_X * s;
  const printMarginBottom = PRINT_MARGIN_BOTTOM * s;

  const fontBold = await doc.embedFont(StandardFonts.HelveticaBold);
  const fontRegular = await doc.embedFont(StandardFonts.Helvetica);

  const textOnDark = rgb(1, 1, 1);
  const subtitleOnDark = rgb(0.92, 0.92, 0.92);
  const textLight = rgb(1, 1, 1);
  const textMutedLight = rgb(0.86, 0.86, 0.86);
  const accentHex = accentHexFromParams(params.primaryColor);
  const accentColor = parseHexColor(accentHex) ?? rgb(0.98, 0.45, 0.09);

  const contentWidth = width - marginX * 2;
  const displayName = toPdfSafeText(formatCtDisplayName(params.ctName));
  const subtitle = toPdfSafeText(params.subtitle?.trim() || DEFAULT_SUBTITLE);

  const hasBackground = await drawFullPageCoverImage(page, doc, width, height, PDF_BACKGROUND_URL);
  if (!hasBackground) {
    page.drawRectangle({ x: 0, y: 0, width, height, color: rgb(0.08, 0.08, 0.1) });
  }

  let headerCursorY = height - 44 * s;

  if (params.logoUrl?.trim()) {
    const imageData = await loadEmbeddableImageBytes(params.logoUrl.trim());
    if (imageData) {
      try {
        const embedded = imageData.isPng
          ? await doc.embedPng(imageData.bytes)
          : await doc.embedJpg(imageData.bytes);
        const maxLogoHeight = 100 * s;
        const maxLogoWidth = 230 * s;
        const logoScale = Math.min(maxLogoWidth / embedded.width, maxLogoHeight / embedded.height);
        const logoW = embedded.width * logoScale;
        const logoH = embedded.height * logoScale;
        const logoX = (width - logoW) / 2;
        const logoY = headerCursorY - logoH;
        page.drawImage(embedded, {
          x: logoX,
          y: logoY,
          width: logoW,
          height: logoH,
        });
        headerCursorY -= logoH + 16 * s;
      } catch {
        // continue without logo
      }
    }
  }

  const titleSizeBase = displayName.length > 36 ? 24 : displayName.length > 24 ? 28 : 32;
  const titleSize = titleSizeBase * s;
  const titleMaxWidth = contentWidth - 16 * s;
  const titleLines = wrapTextToLines(displayName, fontBold, titleSize, titleMaxWidth);
  const titleLineHeight = titleSize + 8 * s;
  drawCenteredLines(page, titleLines, {
    font: fontBold,
    size: titleSize,
    color: textOnDark,
    topY: headerCursorY,
    lineHeight: titleLineHeight,
    pageWidth: width,
  });
  headerCursorY -= titleLines.length * titleLineHeight + 6 * s;

  const subtitleSize = 13 * s;
  const subtitleWidth = fontRegular.widthOfTextAtSize(subtitle, subtitleSize);
  page.drawText(subtitle, {
    x: (width - subtitleWidth) / 2,
    y: headerCursorY - subtitleSize,
    size: subtitleSize,
    font: fontRegular,
    color: subtitleOnDark,
    opacity: 0.95,
  });

  const qrPngDataUrl = await QRCodeLib.toDataURL(params.url.trim(), {
    errorCorrectionLevel: "H",
    margin: 2,
    width: Math.round(1600 * Math.max(1, s)),
    color: { dark: "#000000", light: "#FFFFFF" },
  });
  const qrBytes = await fetch(qrPngDataUrl).then((r) => r.arrayBuffer());
  const qrImage = await doc.embedPng(qrBytes);

  const headerBottomY = headerCursorY - subtitleSize - 18 * s;
  const bottomSectionHeight = 202 * s;
  const minorNoticeSize = 8 * s;
  const minorNoticeLines = wrapTextToLines(
    toPdfSafeText(MINOR_NOTICE),
    fontRegular,
    minorNoticeSize,
    contentWidth - 56 * s,
  );
  const minorLineHeight = minorNoticeSize + 5 * s;
  const minorBlockHeight = minorNoticeLines.length * minorLineHeight;

  const layoutTop = headerBottomY;
  const layoutBottom = printMarginBottom + 4 * s;

  const qrInstructionSize = 13 * s;
  const qrInstructionLines = wrapTextToLines(
    toPdfSafeText(QR_INSTRUCTION),
    fontBold,
    qrInstructionSize,
    contentWidth - 32 * s,
  );
  const qrInstructionLineHeight = qrInstructionSize + 6 * s;
  const qrInstructionBlockHeight = qrInstructionLines.length * qrInstructionLineHeight;

  const glowPad = 16 * s;
  const cardPad = 5 * s;
  const gapTextAboveGlow = 20 * s;
  const gapBelowQr = 14 * s;
  const gapBenefitsToMinor = 10 * s;

  const bottomSectionY = layoutBottom;
  const qrZoneBottom =
    bottomSectionY +
    bottomSectionHeight +
    gapBenefitsToMinor +
    minorBlockHeight +
    gapBelowQr +
    glowPad;
  const qrZoneTop = layoutTop - qrInstructionBlockHeight - gapTextAboveGlow - glowPad;
  const maxQrByHeight = Math.max(200 * s, qrZoneTop - qrZoneBottom - cardPad * 2);
  const qrSize = Math.min(contentWidth * 0.68, maxQrByHeight, 380 * s);
  const cardW = qrSize + cardPad * 2;
  const cardH = qrSize + cardPad * 2;

  const cardX = width / 2 - cardW / 2;
  const cardY = qrZoneBottom;

  const frameBytes = await renderQrCardFramePng(cardW, cardH, accentHex, glowPad, s);
  if (frameBytes) {
    const frameImage = await doc.embedPng(frameBytes);
    page.drawImage(frameImage, {
      x: cardX - glowPad,
      y: cardY - glowPad,
      width: cardW + glowPad * 2,
      height: cardH + glowPad * 2,
    });
  } else {
    page.drawRectangle({
      x: cardX,
      y: cardY,
      width: cardW,
      height: cardH,
      color: rgb(1, 1, 1),
      borderColor: accentColor,
      borderWidth: 3 * s,
    });
  }

  page.drawImage(qrImage, {
    x: cardX + cardPad,
    y: cardY + cardPad,
    width: qrSize,
    height: qrSize,
  });

  const qrInstructionTopY =
    cardY +
    cardH +
    glowPad +
    gapTextAboveGlow +
    qrInstructionSize +
    (qrInstructionLines.length - 1) * qrInstructionLineHeight;
  drawCenteredLines(page, qrInstructionLines, {
    font: fontBold,
    size: qrInstructionSize,
    color: textLight,
    topY: qrInstructionTopY,
    lineHeight: qrInstructionLineHeight,
    pageWidth: width,
  });

  const bottomSectionBytes = await renderPosterBottomSectionPng(contentWidth, accentHex, s);
  if (bottomSectionBytes) {
    const bottomSectionImage = await doc.embedPng(bottomSectionBytes);
    page.drawImage(bottomSectionImage, {
      x: marginX,
      y: bottomSectionY,
      width: contentWidth,
      height: bottomSectionHeight,
    });
  }

  const minorTopY = bottomSectionY + bottomSectionHeight + gapBenefitsToMinor + minorBlockHeight;
  drawCenteredLines(page, minorNoticeLines, {
    font: fontRegular,
    size: minorNoticeSize,
    color: textMutedLight,
    topY: minorTopY,
    lineHeight: minorLineHeight,
    pageWidth: width,
  });

  const outBytes = await doc.save();
  const outCopy = Uint8Array.from(outBytes);
  return new Blob([outCopy.buffer], { type: "application/pdf" });
}
