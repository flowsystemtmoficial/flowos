import React, { useState, useEffect, lazy, Suspense } from "react";
import { Link, useLocation } from "wouter";
import {
  Users,
  Tag,
  Settings,
  ChevronLeft,
  ChevronRight,
  CreditCard,
  Download,
  ChevronDown,
  Wallet,
  Layers,
  UserCheck,
  LogOut,
  Megaphone,
  Home,
  CalendarDays,
  ShoppingBag,
} from "lucide-react";
import { Collapsible, CollapsibleContent } from "@/components/ui/collapsible";
import { Tooltip, TooltipContent, TooltipTrigger } from "@/components/ui/tooltip";
import { cn } from "@/lib/utils";
import { SETTINGS_ROUTES } from "@/lib/settingsRoutes";
import { moduleTabSpring } from "@/lib/motion";
import { motion } from "framer-motion";
import { useAuth } from "@/hooks/use-auth";
import { usePWAInstall } from "@/hooks/use-pwa-install";
import { isNativeApp } from "@/lib/platform";
import { SwitchCtButtonCompact } from "@/components/mobile/SwitchCtButton";
import { prefetchRouteForHref } from "@/lib/routePrefetch";
import { SidebarCtBrand } from "@/components/sidebar/SidebarCtBrand";
import type { MyCT, CtBetaFlags } from "@/hooks/use-ct-context";

const SidebarFinanceCards = lazy(() =>
  import("@/components/sidebar/SidebarFinanceCards").then((m) => ({
    default: m.SidebarFinanceCards,
  })),
);

const NotificationCenter = lazy(() =>
  import("@/components/NotificationCenter").then((m) => ({
    default: m.NotificationCenter,
  })),
);

const navItems = [
  { href: "/", icon: Home, label: "Início", section: "home" },
  { href: "/minhas-turmas", icon: Tag, label: "Minhas Turmas", role: "user", section: "aluno" },
  {
    href: "/minhas-turmas-instrutor",
    icon: Tag,
    label: "Minhas Turmas",
    role: "instructor",
    section: "instrutor",
  },
  {
    href: "/membros",
    icon: Users,
    label: "Membros",
    role: "admin",
    activePrefix: "/membros",
    section: "operacao",
  },
  {
    href: "/gestao-presenca",
    icon: UserCheck,
    label: "Presença",
    role: "admin",
    section: "operacao",
  },
  {
    href: "/academia",
    icon: Layers,
    label: "Academia",
    role: "admin",
    activePrefix: "/academia",
    section: "operacao",
  },
  {
    href: "/loja/produtos",
    icon: ShoppingBag,
    label: "Loja",
    role: "admin",
    activePrefix: "/loja",
    section: "negocios",
  },
  {
    href: "/financeiro/relatorio",
    icon: Wallet,
    label: "Financeiro",
    role: "admin",
    activePrefix: "/financeiro",
    section: "negocios",
  },
  {
    href: "/marketing",
    icon: Megaphone,
    label: "Marketing",
    role: "admin",
    activePrefix: "/marketing",
    section: "negocios",
  },
  {
    href: SETTINGS_ROUTES.perfil,
    icon: Settings,
    label: "Configurações",
    activePrefix: "/configuracoes",
    section: "sistema",
  },
];

export interface SidebarDesktopProps {
  isCollapsed?: boolean;
  onToggle?: () => void;
  isMobile?: boolean;
  onItemClick?: () => void;
  unidade?: MyCT | null;
  betaFlags?: CtBetaFlags | null;
}

export const SIDEBAR_EXPANDED = "w-72";
export const SIDEBAR_COLLAPSED = "w-[4.5rem]";

interface NavItemConfig {
  href?: string;
  icon: React.ComponentType<{ className?: string }>;
  label: string;
  role?: string;
  activePrefix?: string;
  section?: string;
  subItems?: NavItemConfig[];
}

function filterNavSubItems(subs: NavItemConfig[] | undefined, userRole: string): NavItemConfig[] {
  if (!subs) return [];
  return subs
    .filter((sub) => {
      if ("role" in sub && sub.role && sub.role !== userRole) return false;
      return true;
    })
    .map((sub) =>
      sub.subItems
        ? {
            ...sub,
            subItems: filterNavSubItems(sub.subItems, userRole),
          }
        : sub,
    )
    .filter((sub) => !sub.subItems || sub.subItems.length > 0);
}

function flattenNavLeaves(items: NavItemConfig[]): Array<NavItemConfig & { href: string }> {
  const result: Array<NavItemConfig & { href: string }> = [];
  for (const item of items) {
    if (item.subItems) {
      result.push(...flattenNavLeaves(item.subItems));
    } else if (item.href) {
      result.push(item as NavItemConfig & { href: string });
    }
  }
  return result;
}

function hasActiveNavDescendant(
  subs: NavItemConfig[],
  currentPath: string,
  fullLocation: string,
): boolean {
  return subs.some((sub) => {
    if (sub.href) {
      if (sub.href.includes("?")) {
        return fullLocation === sub.href || fullLocation.startsWith(`${sub.href}&`);
      }
      return currentPath === sub.href || currentPath.startsWith(`${sub.href}/`);
    }
    if (sub.subItems) {
      return hasActiveNavDescendant(sub.subItems, currentPath, fullLocation);
    }
    return false;
  });
}

export function SidebarDesktop({
  isCollapsed,
  onToggle,
  isMobile,
  onItemClick,
  unidade,
  betaFlags,
}: SidebarDesktopProps) {
  const [, setLocation] = useLocation();
  const { user, logout } = useAuth();
  const facialEnabled = betaFlags?.facialAttendanceEnabled ?? unidade?.facialAttendanceEnabled;
  const eventsEnabled = betaFlags?.eventsEnabled ?? unidade?.eventsEnabled !== false;
  const storeEnabled = betaFlags?.storeEnabled ?? false;
  const siteEnabled = betaFlags?.siteEnabled ?? false;
  const sponsorsEnabled = betaFlags?.sponsorsEnabled ?? true;
  const { isInstallable, handleInstall } = usePWAInstall();

  const userRole = user?.role;
  const filteredNavItems = userRole
    ? navItems
        .filter((item) => {
          if (item.role && item.role !== userRole) return false;
          if (item.href === "/gestao-presenca" && !facialEnabled) {
            return false;
          }
          if ((item.href === "/eventos" || item.href === "/meus-eventos") && !eventsEnabled) {
            return false;
          }
          if (item.label === "Loja" && !storeEnabled) {
            return false;
          }
          if (item.label === "Marketing" && !siteEnabled && !sponsorsEnabled) {
            return false;
          }
          return true;
        })
        .map((item) => {
          if ("subItems" in item) {
            return {
              ...item,
              subItems: filterNavSubItems(item.subItems as NavItemConfig[] | undefined, userRole),
            };
          }
          return item;
        })
        .filter((item) => !("subItems" in item) || !item.subItems || item.subItems.length > 0)
    : [];

  const NavItem = ({ item, isSubItem = false }: { item: NavItemConfig; isSubItem?: boolean }) => {
    const currentPath = window.location.pathname;
    const currentSearch = window.location.search;
    const fullLocation = currentPath + currentSearch;

    const isPathActive = (href: string, exact = false) => {
      if (!href) return false;
      if (href.includes("?")) {
        return fullLocation === href || fullLocation.startsWith(href + "&");
      }
      if (currentPath === href) return true;
      if (exact || isSubItem) return false;
      return href !== "/" && currentPath.startsWith(`${href}/`);
    };

    const isDescendantActive = item.subItems
      ? hasActiveNavDescendant(item.subItems, currentPath, fullLocation)
      : false;
    const isDirectlyActive = item.activePrefix
      ? currentPath.startsWith(item.activePrefix)
      : isPathActive(item.href ?? "");
    const isLeafActive = Boolean(!item.subItems && isDirectlyActive);
    const isGroupActive = Boolean(item.subItems && isDescendantActive);
    const isActive = isLeafActive || isGroupActive || isDirectlyActive;

    const [isOpen, setIsOpen] = useState(isActive);

    useEffect(() => {
      if (isActive) {
        setIsOpen(true);
      }
    }, [isActive]);

    const handleItemClick = () => {
      if (item.href) {
        setLocation(item.href);
        onItemClick?.();
      } else if (item.subItems && !isCollapsed) {
        setIsOpen(!isOpen);
      }
    };

    const content = (
      <div
        className={cn(
          "flex items-center gap-2 rounded-lg cursor-pointer transition-all duration-200 relative group min-w-0 max-w-full overflow-hidden",
          isCollapsed && !isMobile
            ? cn("justify-center", isLeafActive || isGroupActive ? "p-3" : "px-0 py-2")
            : isLeafActive
              ? "px-3.5 py-2.5"
              : "px-2.5 py-2",
          isSubItem && !isCollapsed && !isLeafActive && "py-1.5 pr-2 pl-2.5",
          isSubItem && !isCollapsed && isLeafActive && "px-3.5 py-2.5",
          isLeafActive && "text-white shadow-md shadow-orange-500/10",
          isGroupActive && "bg-orange-500/10 text-orange-400 border border-orange-500/20 shadow-sm",
          !isLeafActive &&
            !isGroupActive &&
            "text-sidebar-foreground/65 hover:text-sidebar-foreground hover:bg-sidebar-accent/70",
          isSubItem && "text-xs font-medium",
          !isSubItem && "text-sm font-semibold tracking-wide",
        )}
        data-testid={`nav-${item.label.toLowerCase()}`}
        onClick={handleItemClick}
        onMouseEnter={() => {
          if (item.href) prefetchRouteForHref(item.href);
        }}
        onFocus={() => {
          if (item.href) prefetchRouteForHref(item.href);
        }}
      >
        {isLeafActive && (
          <motion.div
            layoutId="sidebar-active"
            className="absolute inset-0 rounded-lg nav-active-glow"
            transition={moduleTabSpring}
          />
        )}
        {isLeafActive && !isCollapsed && (
          <span
            className={cn(
              "absolute top-1/2 -translate-y-1/2 w-0.5 h-5 rounded-full bg-white/90 shadow-[0_0_8px_rgba(255,255,255,0.6)] z-10",
              isSubItem ? "left-0" : "left-1",
            )}
          />
        )}
        <item.icon
          className={cn(
            isSubItem ? "w-3.5 h-3.5" : "w-[1.125rem] h-[1.125rem]",
            "shrink-0 transition-colors duration-200 relative z-10",
            isCollapsed && !isMobile && "w-5 h-5",
            isLeafActive && "text-white",
            isGroupActive && "text-orange-500",
            !isLeafActive &&
              !isGroupActive &&
              "text-sidebar-foreground/45 group-hover:text-orange-500",
          )}
        />
        {!isCollapsed && (
          <span className="whitespace-nowrap truncate flex-1 relative z-10">{item.label}</span>
        )}
        {item.subItems && !isCollapsed && (
          <ChevronDown
            className={cn(
              "w-4 h-4 shrink-0 transition-transform duration-200 opacity-60",
              isOpen && "rotate-180",
              (isLeafActive || isGroupActive) && "text-inherit opacity-90",
            )}
          />
        )}
      </div>
    );

    if (item.subItems) {
      if (isCollapsed && !isMobile) {
        return (
          <Tooltip delayDuration={0}>
            <TooltipTrigger asChild>
              <div className="flex flex-col items-center">{content}</div>
            </TooltipTrigger>
            <TooltipContent side="right" className="p-0 border-none bg-transparent shadow-2xl">
              <div className="flex flex-col gap-0.5 p-2 rounded-2xl bg-popover border border-sidebar-border shadow-card card-accent-top min-w-[200px]">
                <p className="px-3 py-2 text-[10px] font-bold text-muted-foreground uppercase tracking-widest border-b border-border/50 mb-1">
                  {item.label}
                </p>
                {flattenNavLeaves(item.subItems).map((sub) => (
                  <Link key={sub.href} href={sub.href} onClick={onItemClick}>
                    <div
                      className={cn(
                        "flex items-center gap-2 rounded-lg text-[10px] font-semibold transition-all cursor-pointer group",
                        isPathActive(sub.href, true)
                          ? "nav-active-glow text-white px-3 py-2"
                          : "text-sidebar-foreground/70 hover:text-sidebar-foreground hover:bg-sidebar-accent/80 pl-3 pr-2 py-1.5",
                      )}
                    >
                      <sub.icon
                        className={cn(
                          "w-3.5 h-3.5 shrink-0",
                          isPathActive(sub.href, true)
                            ? "text-white"
                            : "text-sidebar-foreground/45 group-hover:text-orange-500",
                        )}
                      />
                      <span>{sub.label}</span>
                    </div>
                  </Link>
                ))}
              </div>
            </TooltipContent>
          </Tooltip>
        );
      }

      return (
        <Collapsible open={isOpen} onOpenChange={setIsOpen} className="min-w-0">
          {content}
          <CollapsibleContent className="ml-3 pl-2 mt-0.5 mb-0 space-y-0 min-w-0 overflow-hidden border-l border-sidebar-border/60 animate-in slide-in-from-top-1 duration-200">
            {item.subItems.map((sub) => (
              <NavItem key={sub.href ?? sub.label} item={sub} isSubItem />
            ))}
          </CollapsibleContent>
        </Collapsible>
      );
    }

    return (
      <div className="min-w-0" onClick={handleItemClick}>
        {isCollapsed && !isMobile ? (
          <Tooltip delayDuration={0}>
            <TooltipTrigger asChild>{content}</TooltipTrigger>
            <TooltipContent side="right" className="font-semibold">
              {item.label}
            </TooltipContent>
          </Tooltip>
        ) : (
          content
        )}
      </div>
    );
  };

  return (
    <div
      className={cn(
        "flex flex-col h-full min-w-0 max-w-full overflow-hidden bg-sidebar/95 backdrop-blur-xl border-r border-sidebar-border transition-all duration-300 ease-in-out",
        isCollapsed && !isMobile ? SIDEBAR_COLLAPSED : "w-full",
      )}
    >
      <div className="shrink-0 divider-glow" />

      <div
        className={cn(
          "shrink-0 min-w-0 overflow-hidden border-b border-sidebar-border/50",
          isCollapsed && !isMobile ? "px-1.5 py-2 flex flex-col items-center gap-2" : "px-3 py-2.5",
        )}
      >
        <div
          className={cn(
            "flex shrink-0 w-full",
            isCollapsed && !isMobile
              ? "flex-col items-center gap-2"
              : "items-center justify-between gap-2",
          )}
        >
          <SidebarCtBrand isCollapsed={isCollapsed} isMobile={isMobile} />
          <Suspense fallback={null}>
            <NotificationCenter />
          </Suspense>
        </div>
      </div>

      {!isCollapsed && (
        <div className="px-3 pb-2 flex items-center gap-2 min-w-0">
          <div className="flex-1 h-px bg-sidebar-border/80" />
          <div className="flex-1 h-px bg-sidebar-border/80" />
        </div>
      )}

      <nav className="flex-1 min-h-0 min-w-0 px-3 pt-0.5 pb-3 space-y-0.5 overflow-y-auto overflow-x-hidden scrollbar-none">
        {filteredNavItems.map((item, index) => {
          const prevSection = index > 0 ? filteredNavItems[index - 1]?.section : undefined;
          const showSectionDivider =
            !isCollapsed &&
            !isMobile &&
            item.section &&
            prevSection &&
            item.section !== prevSection;

          return (
            <React.Fragment key={item.label}>
              {showSectionDivider && (
                <div className="my-2 mx-1 divider-glow opacity-60" aria-hidden />
              )}
              <NavItem item={item} />
            </React.Fragment>
          );
        })}
      </nav>

      {isInstallable && !isNativeApp() && (
        <div className="px-2.5 pb-2">
          <button
            type="button"
            onClick={handleInstall}
            className={cn(
              "w-full flex items-center gap-2.5 rounded-xl text-white transition-all btn-primary-glow bg-primary hover:bg-primary/90 active:scale-[0.98]",
              isCollapsed && !isMobile ? "justify-center p-2.5" : "px-3 py-2.5",
            )}
          >
            <Download className={cn("w-4 h-4 shrink-0", isCollapsed && !isMobile && "w-5 h-5")} />
            {!isCollapsed && <span className="text-xs font-semibold">Instalar app</span>}
          </button>
        </div>
      )}

      <div className="shrink-0 px-2.5 pb-2">
        <SwitchCtButtonCompact />
      </div>

      {user?.role === "admin" && (!isCollapsed || isMobile) && (
        <div className="shrink-0 px-2.5 pb-2 border-t border-sidebar-border/60 pt-2.5">
          <Suspense fallback={<div className="h-20 animate-pulse rounded-xl bg-muted/30" />}>
            <SidebarFinanceCards />
          </Suspense>
        </div>
      )}

      {!isMobile && (
        <div className="shrink-0 p-2.5 border-t border-sidebar-border/60 flex gap-2">
          <button
            type="button"
            onClick={onToggle}
            className={cn(
              "flex-1 flex items-center gap-2 rounded-xl text-sidebar-foreground/55 hover:text-sidebar-foreground hover:bg-sidebar-accent/60 transition-all group border border-transparent hover:border-sidebar-border/50",
              isCollapsed && !isMobile ? "justify-center p-2.5" : "px-3 py-2",
            )}
            aria-label={isCollapsed ? "Expandir menu" : "Recolher menu"}
          >
            {isCollapsed ? (
              <ChevronRight className="w-5 h-5 group-hover:text-orange-500 transition-colors" />
            ) : (
              <>
                <ChevronLeft className="w-4 h-4 group-hover:text-orange-500 transition-colors" />
                <span className="text-[11px] font-semibold">Recolher</span>
              </>
            )}
          </button>
          <button
            type="button"
            onClick={() => logout()}
            className={cn(
              "flex-1 flex items-center gap-2 rounded-xl text-red-500 hover:text-red-400 hover:bg-red-500/10 transition-all border border-transparent hover:border-red-500/20",
              isCollapsed && !isMobile ? "justify-center p-2.5" : "px-3 py-2",
            )}
            aria-label="Sair da conta"
          >
            <LogOut className="w-4 h-4 shrink-0" />
            {!isCollapsed && <span className="text-[11px] font-semibold">Sair</span>}
          </button>
        </div>
      )}
    </div>
  );
}
