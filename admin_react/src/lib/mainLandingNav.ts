export type MainLandingNavLink = {
  href: string;
  label: string;
  id: string;
  /** Exibir na navbar principal (desktop) */
  inHeader?: boolean;
  /** Exibir no rodapé — coluna Produto */
  inFooterProduct?: boolean;
  /** Exibir no rodapé — coluna Recursos */
  inFooterResources?: boolean;
};

export const MAIN_LANDING_NAV_LINKS: MainLandingNavLink[] = [
  {
    href: "#funcionalidades",
    label: "Funcionalidades",
    id: "funcionalidades",
    inHeader: true,
    inFooterProduct: true,
  },
  {
    href: "#produto",
    label: "Produto",
    id: "produto",
    inHeader: true,
    inFooterProduct: true,
  },
  {
    href: "#como-funciona",
    label: "Como funciona",
    id: "como-funciona",
    inHeader: true,
    inFooterProduct: true,
  },
  {
    href: "#beta",
    label: "Beta",
    id: "beta",
    inFooterResources: true,
  },
  {
    href: "#depoimentos",
    label: "Depoimentos",
    id: "depoimentos",
    inHeader: true,
    inFooterProduct: true,
  },
  {
    href: "#precos",
    label: "Preços",
    id: "precos",
    inHeader: true,
    inFooterProduct: true,
  },
  {
    href: "#faq",
    label: "FAQ",
    id: "faq",
    inFooterResources: true,
  },
];

export const MAIN_LANDING_HEADER_LINKS = MAIN_LANDING_NAV_LINKS.filter((l) => l.inHeader);

export const MAIN_LANDING_FOOTER_PRODUCT_LINKS = MAIN_LANDING_NAV_LINKS.filter(
  (l) => l.inFooterProduct,
);

export const MAIN_LANDING_FOOTER_RESOURCE_LINKS = MAIN_LANDING_NAV_LINKS.filter(
  (l) => l.inFooterResources,
);

/** IDs observados pelo header para highlight da seção ativa */
export const MAIN_LANDING_SECTION_IDS = ["top", ...MAIN_LANDING_NAV_LINKS.map((l) => l.id)];

export function scrollToMainLandingSection(href: string) {
  const id = href.replace("#", "");
  const el = document.getElementById(id);
  if (el) {
    el.scrollIntoView({ behavior: "smooth" });
    window.history.replaceState(null, "", href === "#top" ? "/" : `/${href}`);
  }
}

export function handleMainLandingHashOnLoad() {
  const hash = window.location.hash;
  if (!hash) return;
  requestAnimationFrame(() => {
    scrollToMainLandingSection(hash);
  });
}
