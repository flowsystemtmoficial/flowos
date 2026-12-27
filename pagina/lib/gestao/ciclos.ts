// Calendário e leitura dos ciclos da Odisseia. Cada trimestre tem 13 semanas (4 + 4 + 5), como no mapa.
import { obj, str, texts, type Obj } from "./mapping";

export type Ciclo = "ano" | "trimestre" | "mes" | "semana";
export type Status = "feito" | "parcial" | "nao";
export type ReviewItem = { tipo: string; texto: string; status: Status };
export type Review = { veredito: string; itens: ReviewItem[]; notas: Record<string, string>; em: string };
export type Phase = "passado" | "agora" | "futuro";

export const MONTHS = ["Janeiro", "Fevereiro", "Março", "Abril", "Maio", "Junho", "Julho", "Agosto", "Setembro", "Outubro", "Novembro", "Dezembro"];
export const TARGET_KINDS = ["objetivos", "metas", "projetos"] as const;

export const quarterOfMonth = (m: number) => Math.ceil(m / 3);
export const monthsOfQuarter = (q: number) => [1, 2, 3].map((i) => (q - 1) * 3 + i);

export function weeksOfMonth(m: number) {
  const q = quarterOfMonth(m), offset = (m - 1) % 3;
  return Array.from({ length: offset === 2 ? 5 : 4 }, (_, w) => (q - 1) * 13 + offset * 4 + w + 1);
}

export function monthOfWeek(s: number) {
  const q = Math.min(4, Math.ceil(s / 13));
  return (q - 1) * 3 + Math.min(2, Math.floor((s - (q - 1) * 13 - 1) / 4)) + 1;
}

const DAY = 86_400_000;
const midnight = () => {
  const now = new Date();
  return new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
};

/** Semana de hoje dentro do ano; antes dele é a 1ª, depois a 52ª. */
export function currentWeek(ano: number) {
  const days = Math.round((midnight() - new Date(ano, 0, 1).getTime()) / DAY);
  return Math.min(52, Math.max(1, Math.floor(days / 7) + 1));
}

/** Em que ponto do calendário o ano está. */
export function clockOf(ano: number) {
  const today = midnight();
  const start = new Date(ano, 0, 1).getTime(), end = new Date(ano + 1, 0, 1).getTime();
  const days = (ms: number) => Math.round(ms / DAY);
  if (today < start) {
    const left = days(start - today);
    return { big: String(left), label: left === 1 ? "dia para começar" : "dias para começar", pct: 0, started: false };
  }
  if (today >= end) return { big: String(ano), label: "ano encerrado", pct: 100, started: true };
  const day = days(today - start) + 1, total = days(end - start);
  return { big: String(day), label: `dia de ${total}`, pct: Math.round((day / total) * 100), started: true };
}

export function phaseOf(ano: number, q: number): Phase {
  const now = new Date();
  if (now >= new Date(ano, q * 3, 1)) return "passado";
  return now >= new Date(ano, (q - 1) * 3, 1) ? "agora" : "futuro";
}

export const reviewKey = (ciclo: Ciclo, numero: number) =>
  ciclo === "ano" ? "rev_ano" : `rev_${{ trimestre: "q", mes: "m", semana: "s" }[ciclo]}${numero}`;

export function reviewOf(temas: Obj, ciclo: Ciclo, numero = 0): Review {
  const r = obj(temas[reviewKey(ciclo, numero)]);
  return {
    veredito: str(r.veredito),
    itens: Array.isArray(r.itens) ? (r.itens as ReviewItem[]) : [],
    notas: obj(r.notas) as Record<string, string>,
    em: str(r.em),
  };
}

export const targetsIn = (temas: Obj, q: number) =>
  TARGET_KINDS.flatMap((tipo) => texts(temas[`${tipo}_q${q}`]).map((texto) => ({ tipo: tipo as string, texto })));

/** O status fica preso ao texto do alvo: se o alvo muda no mapa, volta a "não revisado". */
export const statusOf = (itens: ReviewItem[], tipo: string, texto: string) =>
  itens.find((i) => i.tipo === tipo && i.texto === texto)?.status;

const POINTS: Record<Status, number> = { feito: 1, parcial: 0.5, nao: 0 };

/** Alvo sem revisão vale zero. `pct` é nulo quando o trimestre não tem alvos. */
export function scoreOf(targets: { tipo: string; texto: string }[], itens: ReviewItem[]) {
  let points = 0, reviewed = 0;
  for (const t of targets) {
    const status = statusOf(itens, t.tipo, t.texto);
    if (status) {
      reviewed++;
      points += POINTS[status];
    }
  }
  return { points, reviewed, total: targets.length, pct: targets.length ? Math.round((points / targets.length) * 100) : null };
}

/** Semanas cumpridas em sequência até hoje; a atual ainda sem revisão não quebra a sequência. */
export function streakBy(verdict: (semana: number) => string, ano: number) {
  if (!clockOf(ano).started) return 0;
  let s = currentWeek(ano);
  if (!verdict(s)) s--;
  let streak = 0;
  while (s >= 1 && verdict(s) === "feito") {
    streak++;
    s--;
  }
  return streak;
}

export const streakOf = (temas: Obj, ano: number) => streakBy((s) => reviewOf(temas, "semana", s).veredito, ano);
