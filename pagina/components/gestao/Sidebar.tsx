"use client";

// Menu do painel: zonas do negócio, favoritos, contadores e flyout quando recolhido.
import { ChevronRight, ChevronsLeft, ChevronsRight, Search, Star, TrendingUp } from "lucide-react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { useRef, useState, useSyncExternalStore, type ReactNode } from "react";
import { Popover, PopoverContent, PopoverTrigger } from "@/components/ui/popover";
import { cn } from "@/lib/utils";
import { hasPath, isHere, MENU, productMenu, SCREENS, ZONES, type MenuItem, type Screen, type Zone, PRODUCTS_GROUP } from "./menu";
import { selectProduct, useSelectedProduct } from "./map-scope";
import { usePendencias, type Badge } from "./usePendencias";
import { useWorkspace } from "@/lib/gestao/business";
import { P } from "@/lib/gestao/product";
import { productsOf } from "@/lib/gestao/prompts/product-map";

const FAVORITES_KEY = "imob_gestao_favoritos";
const MAX_FAVORITES = 6;
const DESKTOP = "(min-width: 1024px)";

/** Telas fixadas, salvas neste navegador. Só usar em componente que não renderiza no servidor. */
export function useFavorites() {
  const [favorites, setFavorites] = useState<string[]>(() => {
    try {
      const saved: unknown = JSON.parse(window.localStorage.getItem(FAVORITES_KEY) ?? "[]");
      return Array.isArray(saved) ? saved.filter((h): h is string => SCREENS.some((s) => s.href === h)) : [];
    } catch {
      return [];
    }
  });
  const toggle = (href: string) => {
    const next = favorites.includes(href) ? favorites.filter((h) => h !== href) : [...favorites, href].slice(0, MAX_FAVORITES);
    window.localStorage.setItem(FAVORITES_KEY, JSON.stringify(next));
    setFavorites(next);
  };
  return [favorites, toggle] as const;
}

const subscribeDesktop = (onChange: () => void) => {
  const query = window.matchMedia(DESKTOP);
  query.addEventListener("change", onChange);
  return () => query.removeEventListener("change", onChange);
};

/** Soma os contadores das telas do grupo; um vermelho deixa o total vermelho. */
function sum(items: MenuItem[], badges: Record<string, Badge>): Badge | undefined {
  const found: Badge[] = items.flatMap((i) => {
    const badge = i.children ? sum(i.children, badges) : i.href ? badges[i.href] : undefined;
    return badge ? [badge] : [];
  });
  if (!found.length) return undefined;
  return { count: found.reduce((total, b) => total + b.count, 0), tone: found.some((b) => b.tone === "red") ? "red" : "amber" };
}

const tone = (badge: Badge) => (badge.tone === "red" ? "bg-red-500 text-white" : "bg-amber-400 text-black");

function Count({ badge }: { badge?: Badge }) {
  if (!badge) return null;
  return (
    <span className={cn("flex h-4 min-w-4 shrink-0 items-center justify-center rounded-full px-1 text-[10px] font-bold tabular-nums", tone(badge))}>
      {badge.count > 99 ? "99+" : badge.count}
    </span>
  );
}

const ROW = "relative flex w-full cursor-pointer items-center gap-2.5 rounded-lg px-2.5 py-1.5 text-left text-sm transition-colors hover:bg-muted";
const activeRow = (zone?: Zone) => cn("bg-gradient-to-r to-transparent font-semibold", zone ? ZONES[zone].active : "from-primary/20");

/** Barra luminosa do item ativo. */
function Marker({ zone }: { zone?: Zone }) {
  return <span aria-hidden className={cn("absolute inset-y-1.5 left-0 w-[3px] rounded-full shadow-[0_0_10px]", zone ? ZONES[zone].bar : "bg-primary shadow-primary/70")} />;
}

type Shared = {
  badges: Record<string, Badge>;
  favorites: string[];
  onToggleFavorite: (href: string) => void;
  onNavigate: () => void;
  /** Produto em foco, para marcar o item certo no menu. */
  selected: string;
};

/** Link de uma tela, com contador e estrela de favorito. */
function ScreenLink({ screen, zone, badges, favorites, onToggleFavorite, onNavigate, selected }: Shared & { screen: MenuItem; zone?: Zone }) {
  const pathname = usePathname();
  const href = screen.href!;
  const active = isHere(screen, pathname, selected);
  const favorite = favorites.includes(href);
  const full = !favorite && favorites.length >= MAX_FAVORITES;
  const hint = favorite ? "Remover dos favoritos" : full ? `Máximo de ${MAX_FAVORITES} favoritos` : "Fixar nos favoritos";
  return (
    <div className="group/screen relative flex items-center">
      <Link href={href} onClick={() => { if (screen.productId) selectProduct(screen.productId); onNavigate(); }} aria-current={active ? "page" : undefined} className={cn(ROW, "min-w-0 pr-8", active && activeRow(zone))}>
        {active && <Marker zone={zone} />}
        <screen.icon className={cn("size-4 shrink-0", active && (zone ? ZONES[zone].text : "text-primary"))} />
        <span className="flex-1 truncate">{screen.label}</span>
        <Count badge={badges[href]} />
      </Link>
      <button
        type="button"
        onClick={() => onToggleFavorite(href)}
        disabled={full}
        aria-pressed={favorite}
        aria-label={`${hint}: ${screen.label}`}
        title={hint}
        className="absolute right-1 flex size-6 cursor-pointer items-center justify-center rounded-md text-muted-foreground hover:text-amber-400 focus-visible:opacity-100 disabled:cursor-not-allowed disabled:hover:text-muted-foreground lg:opacity-0 lg:group-hover/screen:opacity-100"
      >
        <Star className={cn("size-3.5", favorite && "fill-amber-400 text-amber-400")} />
      </button>
    </div>
  );
}

/** Grupo aberto no lugar (menu expandido). */
function Group({ item, open, onOpen, ...shared }: Shared & { item: MenuItem; open: boolean; onOpen: () => void }) {
  const pathname = usePathname();
  const current = isHere(item, pathname, shared.selected);
  const badge = sum(item.children!, shared.badges);
  // Um subgrupo aberto por vez; ao trocar de tela ou de produto, abre o da tela.
  const currentChild = item.children!.find((c) => c.children && isHere(c, pathname, shared.selected))?.label ?? null;
  const key = `${pathname}|${currentChild}`;
  const [nav, setNav] = useState({ key, group: currentChild });
  if (nav.key !== key) setNav({ key, group: currentChild });
  return (
    <div>
      <button type="button" aria-expanded={open} onClick={onOpen} className={cn(ROW, current && "font-semibold")}>
        <item.icon className={cn("size-4 shrink-0", current && item.zone && ZONES[item.zone].text)} />
        <span className="flex-1 truncate">{item.label}</span>
        {!open && <Count badge={badge} />}
        <ChevronRight className={cn("size-4 shrink-0 text-muted-foreground transition-transform", open && "rotate-90")} />
      </button>
      <div inert={!open} className={cn("grid transition-[grid-template-rows] duration-200", open ? "grid-rows-[1fr]" : "grid-rows-[0fr]")}>
        <div className="overflow-hidden">
          <div className="ml-4 space-y-0.5 border-l border-border py-0.5 pl-2">
            {item.children!.map((c) =>
              c.children ? (
                <Group key={`${c.productId ?? ""}:${c.label}`} item={{ ...c, zone: item.zone }} open={nav.group === c.label} onOpen={() => setNav({ key, group: nav.group === c.label ? null : c.label })} {...shared} />
              ) : (
                <ScreenLink key={c.href} screen={c} zone={item.zone} {...shared} />
              ),
            )}
          </div>
        </div>
      </div>
    </div>
  );
}

/** Grupo no menu recolhido: as telas aparecem ao lado, sem expandir o menu. */
function Flyout({ item, ...shared }: Shared & { item: MenuItem }) {
  const pathname = usePathname();
  const [open, setOpen] = useState(false);
  // Aberto pelo mouse não puxa o foco; aberto pelo teclado, puxa.
  const byHover = useRef(false);
  const timer = useRef<number | undefined>(undefined);
  const current = isHere(item, pathname, shared.selected);
  const badge = sum(item.children!, shared.badges);
  const keep = () => window.clearTimeout(timer.current);
  const hover = () => {
    keep();
    if (!open) byHover.current = true;
    setOpen(true);
  };
  const leave = () => {
    keep();
    timer.current = window.setTimeout(() => setOpen(false), 150);
  };
  // Subgrupo vira um título seguido das telas, sem segundo popover.
  const links = (items: MenuItem[]): ReactNode =>
    items.map((c) =>
      c.children ? (
        <div key={`${c.productId ?? ""}:${c.label}`} className="space-y-0.5 pt-1.5">
          <p className="px-2.5 text-[10px] font-bold uppercase tracking-widest text-muted-foreground">{c.label}</p>
          {links(c.children)}
        </div>
      ) : (
        <ScreenLink key={c.href} screen={c} zone={item.zone} {...shared} onNavigate={() => { setOpen(false); shared.onNavigate(); }} />
      ),
    );
  return (
    <Popover open={open} onOpenChange={setOpen}>
      <PopoverTrigger
        aria-label={badge ? `${item.label}: ${badge.count} pendentes` : item.label}
        className={cn(ROW, "justify-center py-2.5", current && activeRow(item.zone))}
        onMouseEnter={hover}
        onMouseLeave={leave}
        onClick={(e) => {
          // Sem isto o clique fecharia o que o mouse acabou de abrir.
          e.preventDefault();
          keep();
          byHover.current = e.detail > 0;
          setOpen(true);
        }}
      >
        {current && <Marker zone={item.zone} />}
        <item.icon className={cn("size-4 shrink-0", current && item.zone && ZONES[item.zone].text)} />
        {badge && <span aria-hidden className={cn("absolute right-1.5 top-1.5 size-2 rounded-full", tone(badge))} />}
      </PopoverTrigger>
      <PopoverContent
        side="right"
        align="start"
        sideOffset={10}
        className="max-h-[80vh] w-64 overflow-y-auto rounded-xl p-2 shadow-xl"
        onMouseEnter={keep}
        onMouseLeave={leave}
        onOpenAutoFocus={(e) => byHover.current && e.preventDefault()}
        onCloseAutoFocus={(e) => byHover.current && e.preventDefault()}
      >
        <p className={cn("px-2.5 pb-1.5 text-[11px] font-bold uppercase tracking-widest", item.zone ? ZONES[item.zone].text : "text-muted-foreground")}>{item.label}</p>
        <div className="space-y-0.5">{links(item.children!)}</div>
      </PopoverContent>
    </Popover>
  );
}

type SidebarProps = Omit<Shared, "badges" | "selected"> & {
  /** Gaveta aberta (celular). */
  open: boolean;
  /** Recolhido; vale só no computador. */
  collapsed: boolean;
  onToggle: () => void;
  onSearch: () => void;
  logo: string;
};

export function Sidebar({ open, collapsed, onToggle, onSearch, logo, ...rest }: SidebarProps) {
  const pathname = usePathname();
  const desktop = useSyncExternalStore(subscribeDesktop, () => window.matchMedia(DESKTOP).matches, () => true);
  const mini = collapsed && desktop;
  const { badges } = usePendencias();
  // No ChefGrowth, "Produto" é organizado pelos produtos cadastrados; sem eles, fica o menu fixo.
  const market = useWorkspace().data?.market;
  const products = P.id === "chefgrowth" && market ? productsOf(market) : [];
  const { product } = useSelectedProduct(products);
  const menu = products.length ? MENU.map((i) => (i.label === PRODUCTS_GROUP ? productMenu(i, products) : i)) : MENU;
  const shared: Shared = { badges, selected: product?.id ?? "", ...rest };

  // Um grupo aberto por vez; ao trocar de tela (menu, busca ou favorito), abre o da tela.
  const current = MENU.find((i) => i.children && hasPath(i, pathname))?.label ?? null;
  const [nav, setNav] = useState({ path: pathname, group: current });
  if (nav.path !== pathname) setNav({ path: pathname, group: current });

  const pinned = rest.favorites.map((href) => SCREENS.find((s) => s.href === href)).filter((s): s is Screen => !!s);
  const footer = "flex w-full cursor-pointer items-center gap-2.5 rounded-lg px-2.5 py-2 text-sm text-muted-foreground hover:bg-muted";

  const renderItem = (item: MenuItem) => {
    if (!item.children) {
      if (!mini) return <ScreenLink key={item.label} screen={item} {...shared} />;
      const active = hasPath(item, pathname);
      return (
        <Link key={item.label} href={item.href!} title={item.label} aria-label={item.label} className={cn(ROW, "justify-center py-2.5", active && activeRow(item.zone))}>
          {active && <Marker zone={item.zone} />}
          <item.icon className="size-4 shrink-0" />
        </Link>
      );
    }
    return mini ? (
      <Flyout key={item.label} item={item} {...shared} />
    ) : (
      <Group key={item.label} item={item} open={nav.group === item.label} onOpen={() => setNav({ path: pathname, group: nav.group === item.label ? null : item.label })} {...shared} />
    );
  };

  return (
    <aside
      className={cn(
        "fixed inset-y-0 left-0 z-40 flex w-64 shrink-0 flex-col border-r border-border bg-card transition-[transform,width] lg:sticky lg:top-0 lg:h-screen lg:translate-x-0",
        !open && "-translate-x-full",
        mini && "lg:w-16",
      )}
    >
      <div className={cn("flex items-center gap-2.5 px-4 py-3", mini && "justify-center px-0")}>
        {logo ? (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={logo} alt="" className="size-6 shrink-0 object-contain" />
        ) : (
          <TrendingUp className="size-6 shrink-0 text-primary" />
        )}
        {!mini && <span className="truncate text-sm font-bold uppercase tracking-wider">{P.name}</span>}
      </div>

      <div className="border-b border-border px-3 pb-3">
        <button
          type="button"
          onClick={onSearch}
          aria-label="Buscar tela"
          title={mini ? "Buscar tela (Ctrl K)" : undefined}
          className={cn(
            "flex w-full cursor-pointer items-center gap-2 rounded-lg border border-border bg-background px-2.5 py-2 text-sm text-muted-foreground transition-colors hover:border-primary/60 hover:text-foreground",
            mini && "justify-center",
          )}
        >
          <Search className="size-4 shrink-0" />
          {!mini && (
            <>
              <span className="flex-1 text-left">Buscar tela…</span>
              <kbd className="rounded border border-border bg-muted px-1.5 font-sans text-[10px]">Ctrl K</kbd>
            </>
          )}
        </button>
      </div>

      <nav aria-label="Menu principal" className="flex-1 space-y-0.5 overflow-y-auto px-3 py-3 [scrollbar-width:none] [&::-webkit-scrollbar]:hidden">
        {menu.filter((i) => !i.zone).map(renderItem)}

        {pinned.length > 0 && (
          <div className="space-y-0.5 pt-3">
            {mini ? (
              <>
                <div className="mx-1 mb-2 h-px bg-border" />
                {pinned.map((s) => {
                  const active = hasPath(s, pathname);
                  return (
                    <Link key={s.href} href={s.href} title={s.label} aria-label={s.label} className={cn(ROW, "justify-center py-2.5", active && activeRow(s.zone))}>
                      {active && <Marker zone={s.zone} />}
                      <s.icon className="size-4 shrink-0 text-amber-400" />
                      {badges[s.href] && <span aria-hidden className={cn("absolute right-1.5 top-1.5 size-2 rounded-full", tone(badges[s.href]))} />}
                    </Link>
                  );
                })}
              </>
            ) : (
              <>
                <p className="px-2.5 pb-1 text-[10px] font-bold uppercase tracking-widest text-muted-foreground">Favoritos</p>
                {pinned.map((s) => <ScreenLink key={s.href} screen={s} zone={s.zone} {...shared} />)}
              </>
            )}
          </div>
        )}

        {(Object.keys(ZONES) as Zone[]).map((zone) => (
          <div key={zone} className="space-y-0.5 pt-3">
            {mini ? (
              <div className={cn("mx-3 mb-2 h-0.5 rounded-full opacity-60", ZONES[zone].bar)} />
            ) : (
              <p className="flex items-center gap-1.5 px-2.5 pb-1 text-[10px] font-bold uppercase tracking-widest">
                <span className={ZONES[zone].text}>{ZONES[zone].label}</span>
                <span className="font-medium normal-case tracking-normal text-muted-foreground">· {ZONES[zone].hint}</span>
              </p>
            )}
            {menu.filter((i) => i.zone === zone).map(renderItem)}
          </div>
        ))}
      </nav>

      <div className="hidden border-t border-border p-3 lg:block">
        <button type="button" onClick={onToggle} aria-expanded={!collapsed} title={collapsed ? "Expandir" : "Recolher"} className={cn(footer, mini && "justify-center")}>
          {mini ? <ChevronsRight className="size-4" /> : <><ChevronsLeft className="size-4" /> Recolher</>}
        </button>
      </div>
    </aside>
  );
}
