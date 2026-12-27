// Contas da Financeiro › Visão geral ("Rota dos 40%"): fases, marcos e o que falta. Só cálculo.
import { clientsFor } from "../investments/model";
import { breakEven, type Unit } from "../costs/model";

/** Margem de lucro mínima, em % do MRR. */
export const MIN = 40;
/** Prazo para o capital investido voltar, no último marco. */
export const PAYBACK_MONTHS = 12;

export const PHASES = [
  { label: "Queima", hint: "a operação gasta mais do que recebe", color: "#EF4444" },
  { label: "Equilíbrio", hint: "as contas fecham", color: "#F59E0B" },
  { label: "Margem segura", hint: `sobra ${MIN}% ou mais`, color: "#22C55E" },
] as const;

export function phaseOf(mrr: number, profit: number, pct: number | null) {
  if (!(mrr > 0) || profit < 0) return 0;
  return pct != null && pct >= MIN ? 2 : 1;
}

/** MRR que dá a margem mínima com o custo atual (mesma conta da margem de hoje, sem custo por cliente). */
export const neededMrr = (cost: number) => cost / (1 - MIN / 100);

/** Clientes para a margem mínima, já com o custo por cliente; null quando nenhuma quantidade chega lá. */
export function clientsForMargin(fixed: number, u: Unit) {
  const left = u.price * (1 - MIN / 100) - u.variable;
  // Folga de ponto flutuante, como no equilíbrio. Margem exige receita: no mínimo 1 cliente.
  return left > 0 ? Math.max(1, Math.ceil(fixed / left - 1e-9)) : null;
}

export type Milestone = { id: "first" | "even" | "margin" | "capital"; title: string; hint: string; clients: number | null };

/** Marcos em ordem de clientes; os impossíveis (null) vão para o fim. */
export function milestonesOf(fixed: number, capital: number, u: Unit): Milestone[] {
  const even = breakEven(fixed, u);
  const list: Milestone[] = [
    { id: "first", title: "Primeiro cliente", hint: "A primeira receita recorrente.", clients: 1 },
    { id: "even", title: "Equilíbrio", hint: "A estrutura sai de graça.", clients: even == null ? null : Math.max(1, even) },
    { id: "margin", title: `Margem de ${MIN}%`, hint: "Zona segura para reinvestir.", clients: clientsForMargin(fixed, u) },
  ];
  if (capital > 0) {
    const back = clientsFor(capital, fixed, PAYBACK_MONTHS, u);
    list.push({ id: "capital", title: "Capital de volta", hint: `O investido retorna em ${PAYBACK_MONTHS} meses.`, clients: back == null ? null : Math.max(1, back) });
  }
  return list.sort((a, b) => (a.clients ?? Infinity) - (b.clients ?? Infinity));
}

export const percent = (v: number) => `${v.toFixed(1).replace(".", ",")}%`;
export const clientsLabel = (n: number) => `${n} ${n === 1 ? "cliente" : "clientes"}`;
