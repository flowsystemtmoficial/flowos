export const MARKETING_ROUTES = {
  base: "/marketing",
  site: "/marketing/site",
  resultados: "/marketing/resultados",
  depoimentos: "/marketing/depoimentos",
  tutoriais: "/marketing/tutoriais",
  patrocinadores: "/marketing/patrocinadores",
  planos: "/marketing/planos",
  pagamentos: "/marketing/pagamentos",
} as const;

export type MarketingTab =
  | "overview"
  | "site"
  | "resultados"
  | "depoimentos"
  | "tutoriais"
  | "patrocinadores"
  | "planos"
  | "pagamentos";

export function getMarketingTabFromPath(path: string): MarketingTab {
  const base = path.split("?")[0] ?? path;
  if (base.startsWith(MARKETING_ROUTES.site)) return "site";
  if (base.startsWith(MARKETING_ROUTES.resultados)) return "resultados";
  if (base.startsWith(MARKETING_ROUTES.depoimentos)) return "depoimentos";
  if (base.startsWith(MARKETING_ROUTES.tutoriais)) return "tutoriais";
  if (base.startsWith(MARKETING_ROUTES.patrocinadores)) return "patrocinadores";
  if (base.startsWith(MARKETING_ROUTES.planos)) return "planos";
  if (base.startsWith(MARKETING_ROUTES.pagamentos)) return "pagamentos";
  return "overview";
}

export function isMarketingPath(path: string): boolean {
  const base = path.split("?")[0] ?? path;
  return base === MARKETING_ROUTES.base || base.startsWith(`${MARKETING_ROUTES.base}/`);
}

export function isMarketingSubPagePath(path: string): boolean {
  const pathname = path.split("?")[0]?.split("#")[0] ?? path;
  return (
    pathname === MARKETING_ROUTES.site ||
    pathname === MARKETING_ROUTES.resultados ||
    pathname === MARKETING_ROUTES.tutoriais ||
    pathname === MARKETING_ROUTES.patrocinadores ||
    pathname === MARKETING_ROUTES.planos
  );
}

export function isMarketingHubPath(path: string): boolean {
  return isMarketingPath(path) && !isMarketingSubPagePath(path);
}

export const SITE_CONTENT_TABS: MarketingTab[] = ["site", "resultados", "depoimentos", "tutoriais"];

export const SPONSOR_TABS: MarketingTab[] = ["patrocinadores", "planos", "pagamentos"];

export function isSiteContentTab(tab: MarketingTab): boolean {
  return SITE_CONTENT_TABS.includes(tab);
}

export function isSponsorTab(tab: MarketingTab): boolean {
  return SPONSOR_TABS.includes(tab);
}
