// Regras da Sala da Marca: campos, completude, detector de voz e contraste.
import { str, type FieldDef, type Obj } from "@/lib/gestao/mapping";
import { lines } from "../personas/model";

export const BRAND: FieldDef[] = [
  ["name", "Nome da marca"], ["voice_tone", "Tom de voz", "long"], ["personality", "Personalidade (uma por linha)", "long"],
  ["keywords", "Palavras que falam com o cliente (uma por linha)", "long"], ["service_terms", "Palavras que descrevem o serviço (uma por linha)", "long"],
  ["avoid_terms", "Palavras a evitar (uma por linha)", "long"], ["master_message", "Mensagem-mestra", "long"],
  ["commercial_message", "Mensagem comercial", "long"], ["notes", "Observações internas", "long"],
];

/** Abre o editor: sem chaves, a ficha inteira. */
export type Edit = (keys?: string[]) => void;

export const labelOf = (key: string) => (BRAND.find(([k]) => k === key)?.[1] ?? "Logo").replace(/ \(.*\)$/, "");
export const fieldsOf = (keys?: string[]) => (keys ? BRAND.filter(([k]) => keys.includes(k)) : BRAND);

export function strength(brand: Obj | undefined, logo: string) {
  const missing = BRAND.map(([k]) => k).filter((k) => !str(brand?.[k]).trim());
  const total = BRAND.length + 1;
  return { missing, percent: Math.round(((total - missing.length - (logo ? 0 : 1)) / total) * 100) };
}

/** "Pé no chão: fala em reais" → título e descrição. */
export const traits = (v: unknown) => lines(v).map((line) => {
  const at = line.indexOf(":");
  return at > 1 && at <= 40 ? { title: line.slice(0, at).trim(), text: line.slice(at + 1).trim() } : { title: line, text: "" };
});

export const sentences = (v: unknown) => lines(v).flatMap((l) => l.split(/(?<=[.!?])\s+/)).filter(Boolean);

export const brandbook = (brand: Obj) =>
  BRAND.filter(([k]) => str(brand[k])).map(([k]) => `## ${labelOf(k)}\n\n${str(brand[k])}`).join("\n\n");

// ── Detector de voz ────────────────────────────────────────────────────────

export type Kind = "avoid" | "house";
export type Part = { text: string; kind?: Kind };

/** Sem acento e em minúsculas, mantendo o tamanho para os índices baterem com o original. */
const fold = (s: string) => s.split("").map((c) => c.normalize("NFD")[0].toLowerCase()[0]).join("");

function find(text: string, term: string, kind: Kind) {
  const words = fold(term.replace(/\(.*?\)/g, " ").replace(/[.,;:!?"“”]+/g, " ").normalize("NFC")).trim().split(/\s+/).filter(Boolean);
  if (!words.length) return [];
  const pattern = words.map((w) => w.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")).join("[\\s,]+");
  return Array.from(text.matchAll(new RegExp(`(?<![\\p{L}\\p{N}])${pattern}(?![\\p{L}\\p{N}])`, "gu")),
    (m) => ({ start: m.index, end: m.index + m[0].length, kind, term }));
}

export const LONG_SENTENCE = 25;

export function inspect(raw: string, avoid: string[], house: string[]) {
  const text = raw.normalize("NFC");
  const folded = fold(text);
  // As proibidas entram primeiro: ganham quando há sobreposição.
  const hits = [...avoid.flatMap((t) => find(folded, t, "avoid")), ...house.flatMap((t) => find(folded, t, "house"))];
  const kept: typeof hits = [];
  for (const h of hits) if (!kept.some((k) => h.start < k.end && h.end > k.start)) kept.push(h);
  kept.sort((a, b) => a.start - b.start);

  const parts: Part[] = [];
  let at = 0;
  for (const h of kept) {
    if (h.start > at) parts.push({ text: text.slice(at, h.start) });
    parts.push({ text: text.slice(h.start, h.end), kind: h.kind });
    at = h.end;
  }
  if (at < text.length) parts.push({ text: text.slice(at) });

  const used = (kind: Kind) => [...new Set(kept.filter((h) => h.kind === kind).map((h) => h.term))];
  const long = text.split(/[.!?\n]+/).filter((s) => s.trim().split(/\s+/).length > LONG_SENTENCE).length;
  return { parts, banned: used("avoid"), ours: used("house"), long };
}

// ── Cor ────────────────────────────────────────────────────────────────────

export const DARK = "#0B0D12";

export const isHex = (v: string) => /^[0-9a-f]{6}$/i.test(v);

function luminance(hex: string) {
  const [r, g, b] = [0, 2, 4].map((i) => {
    const c = parseInt(hex.replace("#", "").slice(i, i + 2), 16) / 255;
    return c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

export function contrast(a: string, b: string) {
  const [hi, lo] = [luminance(a), luminance(b)].sort((x, y) => y - x);
  return (hi + 0.05) / (lo + 0.05);
}

/** Texto preto ou branco, o que ler melhor sobre a cor. */
export const inkOn = (color: string) => (contrast(color, "#000000") >= contrast(color, "#ffffff") ? "#000000" : "#ffffff");
