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
    { id: "catalogo", moduleId: null, label: "Site com catálogo, busca e filtros" },
    { id: "cadastro-leads", moduleId: null, label: "Cadastro de imóveis e funil de leads" },
    { id: "app", moduleId: null, label: "App no navegador e no Android" },
    { id: "qr-redes", moduleId: null, label: "QR code e prévia para redes sociais" },
    { id: "suporte", moduleId: null, label: "Suporte pelo app" },
    { id: "dominio", moduleId: null, label: "Domínio próprio (suaimobiliaria.com.br)" },
    { id: "white-label", moduleId: null, label: "App com a sua marca (white-label)" },
    { id: "implantacao", moduleId: null, label: "Implantação assistida" },
  ],
  plans: [
    {
      id: "essencial",
      name: "Essencial",
      audience: "Corretor autônomo começando no digital",
      monthlyPrice: 97,
      setupPrice: 0,
      setupNote: "Consulte valor de implantação",
      popular: false,
      items: { catalogo: true, "cadastro-leads": true, app: true, "qr-redes": true, suporte: true, dominio: false, "white-label": false, implantacao: false },
    },
    {
      id: "profissional",
      name: "Profissional",
      audience: "Corretor ou imobiliária em crescimento",
      monthlyPrice: 197,
      setupPrice: 0,
      setupNote: "Consulte valor de implantação",
      popular: true,
      items: { catalogo: true, "cadastro-leads": true, app: true, "qr-redes": true, suporte: true, dominio: true, "white-label": false, implantacao: "Pago à parte" },
    },
    {
      id: "imobiliaria",
      name: "Imobiliária",
      audience: "Operação completa com marca própria",
      monthlyPrice: 397,
      setupPrice: 0,
      setupNote: "Consulte valor de implantação",
      popular: false,
      items: { catalogo: true, "cadastro-leads": true, app: true, "qr-redes": true, suporte: true, dominio: true, "white-label": true, implantacao: "Incluída no plano" },
    },
  ],
  addons: [
    { id: "dominio", moduleId: null, label: "Domínio próprio", description: "Seu catálogo no seu endereço, com HTTPS e links curtos para cada imóvel.", price: 0, billing: "consulta", icon: "globe", href: "/produtos/sites" },
    { id: "white-label", moduleId: null, label: "App com sua marca", description: "Nome, logo, cores, tema e vídeo de login com a identidade da imobiliária.", price: 0, billing: "consulta", icon: "palette", href: "/produtos/app" },
    { id: "implantacao", moduleId: null, label: "Implantação assistida", description: "Nossa equipe configura a conta e coloca o site no ar com você.", price: 0, billing: "consulta", icon: "rocket", href: null },
  ],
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
