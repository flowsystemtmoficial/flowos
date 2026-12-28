// Manual de Campo: os 4 manuais são textos com um item por linha, no padrão "Título: instrução".

export type ManualKey = "sales_script" | "onboarding_plan" | "support_manual" | "legal_checklist";

export const MANUALS: [ManualKey, string, string][] = [
  ["sales_script", "Roteiro de vendas", "Pergunta de abertura, conta do ganho e o que não prometer"],
  ["onboarding_plan", "Plano de onboarding", "A primeira semana e o que o painel mostra"],
  ["support_manual", "Manual de suporte", "Como atender e o que fazer quando algo falha"],
  ["legal_checklist", "Checklist jurídico", "Regras que todo canal precisa respeitar"],
];

/** `index` é a posição entre as linhas preenchidas; linha sem título fica com `title` vazio. */
export type Line = { index: number; raw: string; title: string; body: string };

const rows = (text: string) => text.split("\n").map((l) => l.trim()).filter(Boolean);

/** Primeiro ": " fora de aspas, no começo da linha. */
function titleEnd(raw: string) {
  let quoted = false;
  for (let i = 0; i < Math.min(raw.length, 120); i++) {
    const c = raw[i];
    if (c === '"') quoted = !quoted;
    else if (c === "“") quoted = true;
    else if (c === "”") quoted = false;
    else if (c === ":" && !quoted && raw[i + 1] === " ") return i;
  }
  return -1;
}

export const parseLines = (text: string): Line[] =>
  rows(text).map((raw, index) => {
    const at = titleEnd(raw);
    return at > 1
      ? { index, raw, title: raw.slice(0, at).trim(), body: raw.slice(at + 1).trim() }
      : { index, raw, title: "", body: raw };
  });

const flat = (v: string) => v.replace(/\s*\n\s*/g, " ").trim();

export const joinLine = (title: string, body: string) => {
  const t = flat(title).replace(/:+$/, ""), b = flat(body);
  return t && b ? `${t}: ${b}` : t || b;
};

/** Troca a linha `index` (`null` acrescenta no fim); texto vazio apaga. */
export function writeLine(text: string, index: number | null, line: string) {
  const all = rows(text);
  if (index === null) all.push(line);
  else all[index] = line;
  return all.filter(Boolean).join("\n");
}

export const plain = (v: string) => v.normalize("NFD").replace(/\p{Diacritic}/gu, "").toLowerCase();

export const sentences = (body: string) => body.split(/(?<=[.!?]["”]?)\s+(?=["“A-ZÀ-Ú])/).filter(Boolean);

/** Corpo dividido em texto corrido e falas (trechos longos entre aspas). */
export function speech(body: string): { quote: boolean; text: string }[] {
  return body
    .split(/("[^"]{25,}"|“[^”]{25,}”)/)
    .map((part) => {
      const quote = /^["“].{25,}["”]$/.test(part);
      return { quote, text: (quote ? part.slice(1, -1) : part).replace(/^[\s.;,]+/, "").trim() };
    })
    .filter((p) => p.text);
}

// ── Vendas ─────────────────────────────────────────────────────────────────

export const isObjection = (l: Line) => plain(l.title || l.body).startsWith("objec");
export const isRedLine = (l: Line) => plain(l.title).includes("nao promet");

/** O que o cliente diz: os trechos entre aspas do título. */
export const objectionSaid = (l: Line) => {
  const said = [...l.title.matchAll(/["“]([^"”]+)["”]/g)].map((m) => `“${m[1]}”`);
  return said.length ? said.join(" ou ") : l.title.replace(/^obje[cç][aã]o\s*/i, "") || l.body;
};

// ── Onboarding ─────────────────────────────────────────────────────────────

export function dayOf(l: Line): { day: number | "antes" | "depois"; weekday: string } {
  const title = plain(l.title);
  if (title.startsWith("antes")) return { day: "antes", weekday: "" };
  const match = /^dia\s+(\d+)/.exec(title);
  return match
    ? { day: Number(match[1]), weekday: /\(([^,)]+)/.exec(l.title)?.[1] ?? "" }
    : { day: "depois", weekday: "" };
}

// ── Suporte e jurídico ─────────────────────────────────────────────────────

export const isSituation = (l: Line) => plain(l.title).startsWith("quando");
export const escalates = (l: Line) => /\bescal[ea]/i.test(l.body);
export const needsReview = (l: Line) => /\(validar\)/i.test(l.raw);
export const validated = (l: Line) => l.raw.replace(/\s*\(validar\)/gi, "").trim();
