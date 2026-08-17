import type { Id } from "@convex/_generated/dataModel";

export const FINANCE_ROUTES = {
  base: "/financeiro",
  relatorio: "/financeiro/relatorio",
  inadimplentes: "/financeiro/inadimplentes",
  banco: "/financeiro/banco",
  planos: "/financeiro/planos",
  planoNovo: "/financeiro/planos/novo",
  plano: (id: Id<"plans"> | string) => `/financeiro/planos/${id}`,
  cupons: "/financeiro/cupons",
  cupomNovo: "/financeiro/cupons/novo",
  cupom: (id: Id<"discountCoupons"> | string) => `/financeiro/cupons/${id}`,
} as const;

export type FinanceTab = "relatorio" | "inadimplentes" | "banco" | "planos" | "cupons";

export function getFinanceTabFromPath(path: string): FinanceTab {
  const base = path.split("?")[0] ?? path;
  if (base.startsWith(FINANCE_ROUTES.inadimplentes)) return "inadimplentes";
  if (base.startsWith(FINANCE_ROUTES.banco)) return "banco";
  if (base.startsWith(FINANCE_ROUTES.planos)) return "planos";
  if (base.startsWith(FINANCE_ROUTES.cupons)) return "cupons";
  return "relatorio";
}

export function isFinancePath(path: string): boolean {
  const base = path.split("?")[0] ?? path;
  return base === FINANCE_ROUTES.base || base.startsWith(`${FINANCE_ROUTES.base}/`);
}

export function isFinanceHubPath(path: string): boolean {
  const pathname = path.split("?")[0]?.split("#")[0] ?? path;
  return (
    pathname === FINANCE_ROUTES.base ||
    pathname === `${FINANCE_ROUTES.base}/` ||
    pathname.startsWith(`${FINANCE_ROUTES.base}/`)
  );
}
