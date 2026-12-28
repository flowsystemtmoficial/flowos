// Tipos e contas da tela Financeiro › Custos.
import { toNumber } from "@/lib/gestao/business";
import { INFRA_KEY } from "@/lib/gestao/queries";
import { P } from "@/lib/gestao/product";

export const CATEGORIES = ["Infra / VPS", "IA / APIs", "Domínio / SSL", "Mensageria / WhatsApp", "Lojas / Taxas", "Marketing", "Outros"];
/** SaaS que podem dividir um custo. */
export const SAAS: Record<string, string> = {
  fitflow: "FitFlow", sentinela: "Sentinela GPS", agenda: "Agenda OS", grillflow: "GrillFlow", autoflow: "AutoFlow",
  conectaplay: "ConectaPlay", triforce: "Triforce", corretorlink: "CorretorLink", imobgrowth: "ImobGrowth",
  "growth-restaurante": "Growth Restaurante", fightgrowth: "FightGrowth", autogrowth: "AutoGrowth", bioflow: "BioFlow",
};

const COLORS = ["#38BDF8", "#A78BFA", "#34D399", "#FBBF24", "#F472B6", "#FB923C", "#94A3B8"];
export const categoryColor = (category: string) => {
  const i = CATEGORIES.indexOf(category);
  return COLORS[i < 0 ? COLORS.length - 1 : i];
};

export type Cost = {
  _id?: string; id?: string; nome?: string; valor?: number | string; categoria?: string; recorrencia?: string; ativo?: boolean;
  observacoes?: string; platform?: string; platforms?: string[]; domain_id?: string; domainId?: string; domain_name?: string; domainName?: string;
};

export const idOf = (c: { _id?: string; id?: string }) => String(c._id ?? c.id ?? "");

export const platformsOf = (c: Cost) => {
  const list = [c.platform, ...(c.platforms ?? [])].map((p) => (p ?? "").trim().toLowerCase()).filter(Boolean);
  return list.length ? [...new Set(list)] : [INFRA_KEY];
};

/** A parte que cabe a este SaaS. */
export const shareOf = (c: Cost) => toNumber(c.valor) / platformsOf(c).length;

/** Peso mensal (anual ÷ 12; único não pesa no mês). */
export const monthlyOf = (c: Cost) => {
  if (c.ativo === false) return 0;
  const rec = c.recorrencia ?? "mensal";
  return rec === "mensal" ? shareOf(c) : rec === "anual" ? shareOf(c) / 12 : 0;
};

export function totals(costs: Cost[]) {
  const active = costs.filter((c) => c.ativo !== false);
  const sum = (rec: string) => active.filter((c) => (c.recorrencia ?? "mensal") === rec).reduce((s, c) => s + shareOf(c), 0);
  return {
    monthly: active.reduce((s, c) => s + monthlyOf(c), 0),
    yearlyDirect: sum("anual"),
    once: sum("unico"),
    active: active.length,
  };
}

export function byCategory(costs: Cost[]) {
  const map = new Map<string, number>();
  for (const c of costs) {
    const value = monthlyOf(c);
    if (value > 0) map.set(c.categoria || "Outros", (map.get(c.categoria || "Outros") ?? 0) + value);
  }
  return [...map].map(([category, value]) => ({ category, value })).sort((a, b) => b.value - a.value);
}

/** O que cada cliente paga e custa. */
export type Unit = { price: number; setup: number; variable: number; once: number; planName: string };

export const contribution = (u: Unit) => u.price - u.variable;

/** Menor mensalidade inteira que deixa `margin` (0 a 1) de sobra sobre o custo mensal do cliente. */
export const priceForMargin = (variable: number, margin: number) => Math.ceil(variable / (1 - margin) - 1e-9);

/** Quando a parte da ativação que o setup não cobre volta pela sobra mensal. */
export function payback(once: number, setup: number, left: number) {
  const pending = once - setup;
  if (pending <= 0) return "no ato, pelo setup";
  if (left <= 0) return "nunca, com a sobra atual";
  const months = Math.ceil(pending / left);
  return `em ${months} ${months === 1 ? "mês" : "meses"}`;
}

/** Clientes que pagam o custo fixo; null quando nenhum número de clientes paga. */
export function breakEven(fixed: number, u: Unit) {
  const left = contribution(u);
  if (left <= 0) return null;
  // Folga de ponto flutuante: 45 / 15 não pode virar 4 clientes.
  return Math.max(0, Math.ceil(fixed / left - 1e-9));
}

export function scenario(clients: number, fixed: number, u: Unit) {
  const revenue = clients * u.price;
  const cost = fixed + clients * u.variable;
  const profit = revenue - cost;
  return { revenue, cost, profit, margin: revenue > 0 ? (profit / revenue) * 100 : null };
}
