/**
 * Planos exibidos em /planos.
 *
 * Os planos são gerenciados no Triforce (ImobGrowth › Precificação › Planos do site), montados a partir
 * do Banco de Módulos, e chegam publicados por `GET /api/imobgrowth/public/plans` (ver `lib/imobgrowth.ts`).
 * Se a API falhar ou nada tiver sido publicado, o site pede para consultar os valores.
 * O sistema não aplica limites por plano: plano e mensalidade de cada cliente são definidos no Triforce.
 */

export type BillingCycle = "monthly" | "yearly";

/** true = incluído, false = não incluído, string = incluído com observação (ex.: "Pago à parte"). */
export type FeatureValue = boolean | string;

/** Linha da tabela de recursos (um módulo do Banco de Módulos). */
export type PlanRow = { id: string; moduleId: string | null; label: string };

export type Plan = {
  id: string;
  name: string;
  audience: string;
  monthlyPrice: number;
  setupPrice: number;
  setupNote: string;
  popular: boolean;
  /** Por id de linha. Linha ausente = não incluída. */
  items: Record<string, FeatureValue>;
};

export type AddonIcon = "globe" | "palette" | "rocket" | "sparkles" | "shield" | "chart" | "users" | "phone";

export type PlanAddon = {
  id: string;
  moduleId: string | null;
  label: string;
  description: string;
  price: number;
  billing: "mensal" | "unico" | "consulta";
  icon: AddonIcon;
  href: string | null;
};

export type PlanCatalog = {
  version: 1;
  /** Desconto do ciclo anual sobre o mensal (0.2 = 20%). */
  yearlyDiscount: number;
  rows: PlanRow[];
  plans: Plan[];
  addons: PlanAddon[];
};

/**
 * Só o catálogo publicado, e com o mínimo para renderizar. Sem ele o site não mostra preço:
 * não existe preço reserva no código.
 */
export function usableCatalog(c: PlanCatalog | null | undefined): PlanCatalog | null {
  if (!c || !Array.isArray(c.plans) || c.plans.length === 0 || !Array.isArray(c.rows)) return null;
  return {
    version: 1,
    yearlyDiscount: Number.isFinite(c.yearlyDiscount) ? c.yearlyDiscount : 0.2,
    rows: c.rows,
    plans: c.plans.map((p) => ({ ...p, items: p.items ?? {} })),
    addons: Array.isArray(c.addons) ? c.addons : [],
  };
}

export function planValue(plan: Plan, rowId: string): FeatureValue {
  return plan.items[rowId] ?? false;
}

export function planPrice(plan: Plan, cycle: BillingCycle, yearlyDiscount: number) {
  const perMonth = cycle === "yearly" ? Math.round(plan.monthlyPrice * (1 - yearlyDiscount)) : plan.monthlyPrice;
  return { perMonth, yearlyTotal: perMonth * 12 };
}

export function addonPrice(addon: PlanAddon) {
  if (addon.billing === "consulta" || !addon.price) return "Sob consulta";
  return `${brl(addon.price)}${addon.billing === "mensal" ? "/mês" : " (pagamento único)"}`;
}

export const brl = (n: number) =>
  n.toLocaleString("pt-BR", { style: "currency", currency: "BRL", maximumFractionDigits: n % 1 === 0 ? 0 : 2 });
