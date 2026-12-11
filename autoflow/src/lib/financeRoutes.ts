export const FINANCE_SECTIONS = [
  "visao-geral",
  "parcelas",
  "contratos",
  "fluxo-caixa",
  "inadimplencia",
] as const;

export type FinanceSection = (typeof FINANCE_SECTIONS)[number];

export const financeRoutes = {
  base: "/financeiro",
  visaoGeral: "/financeiro/visao-geral",
  parcelas: "/financeiro/parcelas",
  contratos: "/financeiro/contratos",
  fluxoCaixa: "/financeiro/fluxo-caixa",
  inadimplencia: "/financeiro/inadimplencia",
} as const;

export function isFinanceSection(value: string): value is FinanceSection {
  return (FINANCE_SECTIONS as readonly string[]).includes(value);
}

export const FINANCE_SECTION_LABELS: Record<FinanceSection, string> = {
  "visao-geral": "Visão geral",
  parcelas: "Parcelas",
  contratos: "Contratos",
  "fluxo-caixa": "Fluxo de caixa",
  inadimplencia: "Inadimplência",
};
