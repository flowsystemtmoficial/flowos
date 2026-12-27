// Contas da Sala de Guerra do Preço (Financeiro › Precificação).
import { competitorMap, list, str, type Obj } from "@/lib/imob-gestao/mapping";
import type { Catalog, Plan, PlanRow, PlanValue } from "@/lib/imob-gestao/plans";
import { money } from "@/lib/imob-gestao/tenants";

export type Level = "good" | "warn" | "bad" | "none";

export const LEVEL_COLOR: Record<Level, string> = { good: "#10B981", warn: "#F59E0B", bad: "#EF4444", none: "#94A3B8" };

/** Ganho do cliente no 1º ano dividido pelo que ele paga no 1º ano. */
export function roi(gain: number, setup: number, monthly: number) {
  const year1 = setup + monthly * 12;
  return year1 > 0 ? (gain * 12) / year1 : 0;
}

/** Maior mensalidade que ainda entrega o retorno `target` no 1º ano. */
export const priceFor = (target: number, gain: number, setup: number) => Math.max(0, gain / target - setup / 12);

export function verdict(value: number): { label: string; text: string; level: Level } {
  if (value >= 5) return { label: "Óbvio", text: "O retorno vende sozinho", level: "good" };
  if (value >= 3) return { label: "Forte", text: "Fácil de justificar", level: "good" };
  if (value >= 1.5) return { label: "Aceitável", text: "Precisa de prova de resultado", level: "warn" };
  return { label: "Difícil", text: "O cliente quase não ganha", level: "bad" };
}

/** Meses até a implantação se pagar; null quando nunca. */
export function payback(setup: number, gain: number, monthly: number) {
  if (setup <= 0) return 0;
  return gain > monthly ? Math.ceil(setup / (gain - monthly)) : null;
}

/** Primeiro valor em reais de um texto livre ("R$ 74,99/mês", "129,90"). Preço anual fica de fora. */
export function parsePrice(text: string) {
  if (/\/\s*ano|anual/i.test(text)) return 0;
  const found = text.match(/R\$\s*(\d[\d.]*(?:,\d{1,2})?)/i) ?? text.match(/^\s*(\d[\d.]*(?:,\d{1,2})?)/);
  if (!found) return 0;
  let n = found[1];
  if (n.includes(",")) n = n.replace(/\./g, "").replace(",", ".");
  else if (!/\.\d{1,2}$/.test(n)) n = n.replace(/\./g, "");
  return Number(n) || 0;
}

export type Rival = { name: string; price: number };

/** Menor plano mensal de cada concorrente cadastrado, do mais barato ao mais caro. */
export function rivals(details: Obj): Rival[] {
  return list(competitorMap(details).concorrentes)
    .flatMap((c) => {
      const prices = list(c.planos).map((p) => parsePrice(str(p.preco))).filter((v) => v > 0);
      return prices.length && str(c.nome) ? [{ name: str(c.nome), price: Math.min(...prices) }] : [];
    })
    .sort((a, b) => a.price - b.price);
}

export type Kind = "ready" | "soon" | "off";

export const kindOf = (v: PlanValue | undefined): Kind =>
  !v ? "off" : typeof v === "string" && /em breve/i.test(v) ? "soon" : "ready";

/** Onde a linha fica na matriz: pronta em algum plano, senão "em breve", senão fora. */
export function rowKind(row: PlanRow, plans: Plan[]): Kind {
  const kinds = plans.map((p) => kindOf(p.items[row.id]));
  return kinds.includes("ready") ? "ready" : kinds.includes("soon") ? "soon" : "off";
}

export function countKinds(plan: Plan, rows: PlanRow[]) {
  const count = { ready: 0, soon: 0, off: 0 };
  for (const r of rows) count[kindOf(plan.items[r.id])]++;
  return count;
}

const same = (a: unknown, b: unknown) => JSON.stringify(a) === JSON.stringify(b);

/** O que muda no site ao publicar, em texto. */
export function changes(from: Catalog | null, to: Catalog): string[] {
  if (!from) return ["Primeira publicação do catálogo"];
  const out: string[] = [];
  for (const p of to.plans) {
    const old = from.plans.find((x) => x.id === p.id);
    if (!old) {
      out.push(`Novo plano: ${p.name}`);
      continue;
    }
    if (old.monthlyPrice !== p.monthlyPrice) out.push(`${p.name}: mensalidade ${money(old.monthlyPrice)} → ${money(p.monthlyPrice)}`);
    if (old.setupPrice !== p.setupPrice) out.push(`${p.name}: implantação ${money(old.setupPrice)} → ${money(p.setupPrice)}`);
    const marks = to.rows.filter((r) => from.rows.some((x) => x.id === r.id) && !same(old.items[r.id], p.items[r.id])).length;
    if (marks) out.push(`${p.name}: ${marks} ${marks === 1 ? "marcação de módulo" : "marcações de módulos"}`);
    if (!same([old.name, old.audience, old.setupNote, old.popular, old.screens], [p.name, p.audience, p.setupNote, p.popular, p.screens])) {
      out.push(`${p.name}: dados do plano`);
    }
  }
  for (const p of from.plans) if (!to.plans.some((x) => x.id === p.id)) out.push(`Plano removido: ${p.name}`);
  if (from.yearlyDiscount !== to.yearlyDiscount) {
    out.push(`Desconto anual ${Math.round(from.yearlyDiscount * 100)}% → ${Math.round(to.yearlyDiscount * 100)}%`);
  }
  const groups: [string, { id: string; label: string }[], { id: string; label: string }[]][] = [["Módulo", from.rows, to.rows], ["Adicional", from.addons, to.addons]];
  for (const [label, a, b] of groups) {
    for (const item of b) {
      const old = a.find((x) => x.id === item.id);
      if (!old) out.push(`${label} novo: ${item.label}`);
      else if (!same(old, item)) out.push(`${label} alterado: ${item.label}`);
    }
    for (const item of a) if (!b.some((x) => x.id === item.id)) out.push(`${label} removido: ${item.label}`);
  }
  // Sobrou diferença sem nome: só a ordem mudou.
  if (!out.length && !same(from, to)) out.push("Ordem dos itens");
  return out;
}
