/**
 * Planos exibidos em /planos.
 *
 * Os planos são gerenciados no Triforce (ImobGrowth › Precificação › Planos do site), montados a partir
 * do Banco de Módulos, e chegam publicados por `GET /api/imobgrowth/public/plans` (ver `lib/imobgrowth.ts`).
 * `FALLBACK_CATALOG` só é usado se a API falhar ou nada tiver sido publicado ainda.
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

export const FALLBACK_CATALOG: PlanCatalog = {
  version: 1,
  yearlyDiscount: 0.2,
  rows: [
    { id: "app-leads", moduleId: null, label: "App do corretor e painel de leads" },
    { id: "imoveis", moduleId: null, label: "Imóveis cadastrados" },
    { id: "site", moduleId: null, label: "Site-catálogo com a sua marca" },
    { id: "dominio", moduleId: null, label: "Domínio próprio" },
    { id: "follow-up", moduleId: null, label: "Follow-up de leads" },
    { id: "configuracao", moduleId: null, label: "Configuração da conta" },
    { id: "suporte", moduleId: null, label: "Suporte" },
    { id: "ia-whatsapp", moduleId: null, label: "Atendimento por IA no WhatsApp" },
    { id: "portais", moduleId: null, label: "Integração com portais (ZAP, Viva Real, OLX)" },
  ],
  plans: [
    {
      id: "imobgrowth",
      name: "ImobGrowth",
      audience: "Corretor autônomo e imobiliária pequena: app e site-catálogo com a sua marca",
      monthlyPrice: 147,
      setupPrice: 297,
      setupNote: "Configuração feita junto com você",
      popular: false,
      items: {
        "app-leads": true,
        imoveis: true,
        site: true,
        dominio: true,
        "follow-up": "Lembretes na agenda",
        configuracao: "Feita junto com você",
        suporte: "WhatsApp",
        "ia-whatsapp": "Em breve",
        portais: "Em breve",
      },
    },
  ],
  addons: [],
};

/** Usa o catálogo publicado só se ele tiver o mínimo para renderizar a página. */
export function usableCatalog(c: PlanCatalog | null | undefined): PlanCatalog {
  if (!c || !Array.isArray(c.plans) || c.plans.length === 0 || !Array.isArray(c.rows)) return FALLBACK_CATALOG;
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
