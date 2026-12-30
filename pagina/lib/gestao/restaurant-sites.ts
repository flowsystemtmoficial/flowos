// Sites de restaurante publicados em `app/(sites)/`. Site novo de restaurante entra aqui.
export const SITES_BASE = "https://sites.fgaos.com.br";

export type RestaurantSite = { slug: string; name: string; menuPath?: string };

export const RESTAURANT_SITES: RestaurantSite[] = [
  { slug: "riva", name: "Churrascaria O Riva", menuPath: "/riva/cardapio" },
  { slug: "miraima", name: "Barraca O Miraíma", menuPath: "/miraima/cardapio" },
  { slug: "crush-burger", name: "Crush Burger" },
];
