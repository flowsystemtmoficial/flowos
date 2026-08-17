import type { CtBetaFlags, MyCT } from "@/hooks/use-ct-context";
import { SETTINGS_ROUTES } from "@/lib/settingsRoutes";
import type { MobileNavIconKey } from "@/lib/mobile-nav-icons";

export type MobileNavCategory = "negocios" | "operacao" | "eventos" | "sistema" | "aluno";

export type MobileNavItem = {
  id: string;
  href: string;
  label: string;
  iconKey: MobileNavIconKey;
  role?: string;
  activePrefix?: string;
  hide?: boolean;
  category?: MobileNavCategory;
};

const CATEGORY_LABELS: Record<MobileNavCategory, string> = {
  negocios: "Negócios",
  operacao: "Operação",
  eventos: "Eventos",
  sistema: "Sistema",
  aluno: "Aluno",
};

export type GroupedMobileNavItems = {
  category: MobileNavCategory;
  label: string;
  items: MobileNavItem[];
}[];

export function groupOverflowNavItems(items: MobileNavItem[]): GroupedMobileNavItems {
  const order: MobileNavCategory[] = ["negocios", "operacao", "eventos", "aluno", "sistema"];
  const groups = new Map<MobileNavCategory, MobileNavItem[]>();

  for (const item of items) {
    const category = item.category ?? "sistema";
    const list = groups.get(category) ?? [];
    list.push(item);
    groups.set(category, list);
  }

  return order
    .filter((category) => groups.has(category))
    .map((category) => ({
      category,
      label: CATEGORY_LABELS[category],
      items: groups.get(category)!,
    }));
}

export type MobileNavDensity = "comfortable" | "compact" | "dense";

/** Bottom padding reserved for main content above the floating mobile nav. */
export const MOBILE_BOTTOM_NAV_CONTENT_OFFSET = "9rem";

/** Tailwind v4 requires a full static literal — do not interpolate the offset here. */
export const MOBILE_BOTTOM_NAV_CONTENT_PADDING_CLASS =
  "pb-[calc(9rem+var(--ff-safe-bottom))]" as const;

export function getMobileNavDensity(totalSlots: number): MobileNavDensity {
  if (totalSlots <= 6) return "compact";
  return "dense";
}

function tabIdFromHref(href: string): string {
  if (href === "/") return "home";
  if (href.startsWith("/membros")) return "members";
  if (href.startsWith("/academia")) return "academy";
  if (href.startsWith("/financeiro")) return "finance";
  if (href.startsWith("/loja")) return "store";
  if (href.startsWith("/marketing")) return "marketing";
  if (href === "/minhas-turmas") return "classes";
  if (href === "/minhas-turmas-instrutor") return "classes-instructor";
  if (href === "/mensalidades") return "payments";
  if (href === "/meus-eventos") return "my-events";
  if (href === "/eventos") return "events";
  if (href === "/gestao-presenca") return "attendance";
  if (href.startsWith("/configuracoes")) return "settings";
  return href.replace(/^\//, "").replace(/\//g, "-") || "home";
}

function iconKeyForHref(href: string): MobileNavIconKey {
  const id = tabIdFromHref(href);
  const map: Record<string, MobileNavIconKey> = {
    home: "home",
    members: "users",
    academy: "layers",
    finance: "wallet",
    store: "shopping-bag",
    marketing: "megaphone",
    classes: "tag",
    "classes-instructor": "tag",
    payments: "clock",
    "my-events": "calendar",
    events: "calendar",
    attendance: "user-check",
    settings: "user",
  };
  return map[id] ?? "home";
}

export function getMobileMainNavItems(
  role: string | undefined,
  betaFlags: CtBetaFlags | null,
  myCT?: MyCT | null | undefined,
): MobileNavItem[] {
  const items: MobileNavItem[] = [
    { id: "home", href: "/", label: "Painel", iconKey: "home" },
    {
      id: "members",
      href: "/membros",
      label: "Membros",
      iconKey: "users",
      role: "admin",
      activePrefix: "/membros",
    },
    {
      id: "academy",
      href: "/academia",
      label: "Academia",
      iconKey: "layers",
      role: "admin",
      activePrefix: "/academia",
    },
    {
      id: "store",
      href: "/loja/produtos",
      label: "Loja",
      iconKey: "shopping-bag",
      role: "admin",
      activePrefix: "/loja",
      hide: !(betaFlags?.storeEnabled ?? myCT?.storeEnabled),
      category: "negocios",
    },
    {
      id: "finance",
      href: "/financeiro/relatorio",
      label: "Financeiro",
      iconKey: "wallet",
      role: "admin",
      activePrefix: "/financeiro",
    },
    {
      id: "marketing",
      href: "/marketing",
      label: "Marketing",
      iconKey: "megaphone",
      role: "admin",
      activePrefix: "/marketing",
      hide:
        !(betaFlags?.siteEnabled ?? myCT?.siteEnabled) &&
        !(betaFlags?.sponsorsEnabled ?? myCT?.sponsorsEnabled),
      category: "negocios",
    },
    {
      id: "classes",
      href: "/minhas-turmas",
      label: "Turmas",
      iconKey: "tag",
      role: "user",
    },
    {
      id: "classes-instructor",
      href: "/minhas-turmas-instrutor",
      label: "Turmas",
      iconKey: "tag",
      role: "instructor",
    },
    {
      id: "payments",
      href: "/mensalidades",
      label: "Pagos",
      iconKey: "clock",
      role: "user",
    },
    {
      id: "payments-instructor",
      href: "/mensalidades",
      label: "Pagos",
      iconKey: "clock",
      role: "instructor",
      category: "aluno",
    },
    {
      id: "settings",
      href: SETTINGS_ROUTES.perfil,
      label: "Perfil",
      iconKey: "user",
      activePrefix: "/configuracoes",
      category: "sistema",
    },
  ];

  return items.filter((item) => (!item.role || item.role === role) && !item.hide);
}

export function getMobileMoreNavItems(
  role: string | undefined,
  betaFlags: CtBetaFlags | null,
  myCT: MyCT | null | undefined,
): MobileNavItem[] {
  const items: MobileNavItem[] = [
    {
      id: "attendance",
      href: "/gestao-presenca",
      label: "Presença",
      iconKey: "user-check",
      role: "admin",
      hide: !(betaFlags?.facialAttendanceEnabled ?? myCT?.facialAttendanceEnabled),
      category: "operacao",
    },
    {
      id: "events",
      href: "/eventos",
      label: "Eventos",
      iconKey: "calendar",
      role: "admin",
      hide: !(betaFlags?.eventsEnabled ?? myCT?.eventsEnabled),
      category: "eventos",
    },
    {
      id: "my-events",
      href: "/meus-eventos",
      label: "Eventos",
      iconKey: "calendar",
      role: "user",
      hide: !(betaFlags?.eventsEnabled ?? myCT?.eventsEnabled),
      category: "aluno",
    },
  ];

  return items.filter((item) => (!item.role || item.role === role) && !item.hide);
}

export function isMobileNavItemActive(
  location: string,
  item: Pick<MobileNavItem, "href" | "activePrefix">,
): boolean {
  if (item.activePrefix) {
    if (item.activePrefix === "/loja") {
      return (
        location.startsWith("/loja") &&
        !location.startsWith("/loja/produto/") &&
        !location.startsWith("/loja/pedido/") &&
        !location.startsWith("/loja/finalizar")
      );
    }
    return location.startsWith(item.activePrefix);
  }
  if (item.href === "/membros") return location.startsWith("/membros");
  if (item.href === SETTINGS_ROUTES.perfil) {
    return location.startsWith("/configuracoes");
  }
  return location === item.href;
}

export type MobileBottomNavResolution = {
  primaryItems: MobileNavItem[];
  overflowItems: MobileNavItem[];
};

const PRIMARY_TAB_IDS: Record<string, string[]> = {
  admin: ["home", "academy", "finance", "settings"],
  user: ["home", "classes", "payments", "my-events", "settings"],
  instructor: ["home", "classes-instrutor", "settings"],
};

const MAX_PRIMARY_TABS = 5;

export function resolveMobileBottomNav(
  role: string | undefined,
  betaFlags: CtBetaFlags | null,
  myCT: MyCT | null | undefined,
): MobileBottomNavResolution {
  const allItems = [
    ...getMobileMainNavItems(role, betaFlags, myCT),
    ...getMobileMoreNavItems(role, betaFlags, myCT),
  ];

  const primaryIds = PRIMARY_TAB_IDS[role ?? ""] ?? ["home", "settings"];
  const primaryItems: MobileNavItem[] = [];
  const overflowItems: MobileNavItem[] = [];

  for (const id of primaryIds) {
    const item = allItems.find((entry) => entry.id === id);
    if (item && primaryItems.length < MAX_PRIMARY_TABS) {
      primaryItems.push(item);
    }
  }

  if (primaryItems.length === 0 && allItems.length > 0) {
    primaryItems.push(...allItems.slice(0, MAX_PRIMARY_TABS));
  }

  const primaryIdSet = new Set(primaryItems.map((item) => item.id));
  for (const item of allItems) {
    if (!primaryIdSet.has(item.id) && role !== "admin") {
      overflowItems.push(item);
    }
  }

  return { primaryItems, overflowItems };
}

export function findActiveTabId(location: string, tabs: MobileNavItem[]): string {
  const direct = tabs.find((item) => isMobileNavItemActive(location, item));
  if (direct) return direct.id;

  return tabs[0]?.id ?? "home";
}

export function findNavItemById(id: string, tabs: MobileNavItem[]): MobileNavItem | undefined {
  return tabs.find((item) => item.id === id);
}

export { tabIdFromHref, iconKeyForHref };
