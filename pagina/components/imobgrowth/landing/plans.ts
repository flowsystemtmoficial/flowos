/**
 * Planos exibidos em /planos. Valores de EXEMPLO: ajuste aqui os preços e o que cada plano inclui.
 * Isto é só a vitrine comercial: o sistema não aplica limites por plano (plano e mensalidade de cada
 * cliente são definidos manualmente no Triforce).
 */

export type BillingCycle = "monthly" | "yearly";

/** Desconto do ciclo anual sobre o mensal (0.2 = 20%). */
export const YEARLY_DISCOUNT = 0.2;

/** true = incluído, false = não incluído, string = incluído com observação (ex.: "Pago à parte"). */
export type FeatureValue = boolean | string;

export type Plan = {
  id: string;
  name: string;
  audience: string;
  monthlyPrice: number;
  popular?: boolean;
  features: FeatureValue[];
};

/** Linhas da tabela de recursos; a ordem casa com `Plan.features`. */
export const PLAN_FEATURES = [
  "Site com catálogo, busca e filtros",
  "Cadastro de imóveis e funil de leads",
  "App no navegador e no Android",
  "QR code e prévia para redes sociais",
  "Suporte pelo app",
  "Domínio próprio (suaimobiliaria.com.br)",
  "App com a sua marca (white-label)",
  "Implantação assistida",
];

export const PLANS: Plan[] = [
  {
    id: "essencial",
    name: "Essencial",
    audience: "Corretor autônomo começando no digital",
    monthlyPrice: 97,
    features: [true, true, true, true, true, false, false, false],
  },
  {
    id: "profissional",
    name: "Profissional",
    audience: "Corretor ou imobiliária em crescimento",
    monthlyPrice: 197,
    popular: true,
    features: [true, true, true, true, true, true, false, "Pago à parte"],
  },
  {
    id: "imobiliaria",
    name: "Imobiliária",
    audience: "Operação completa com marca própria",
    monthlyPrice: 397,
    features: [true, true, true, true, true, true, true, "Incluída no plano"],
  },
];

export function planPrice(plan: Plan, cycle: BillingCycle) {
  const perMonth = cycle === "yearly" ? Math.round(plan.monthlyPrice * (1 - YEARLY_DISCOUNT)) : plan.monthlyPrice;
  return { perMonth, yearlyTotal: perMonth * 12 };
}

export const brl = (n: number) => n.toLocaleString("pt-BR", { style: "currency", currency: "BRL", maximumFractionDigits: 0 });
