import React, { useState, useEffect, useRef } from "react";
import { Link, useLocation } from "wouter";
import {
  Settings,
  ChevronLeft,
  ChevronRight,
  Download,
  ChevronDown,
  Home,
  LogOut,
  Car,
  Users,
  Wallet,
  type LucideIcon,
} from "lucide-react";
import {
  Collapsible,
  CollapsibleContent,
} from "@/components/ui/collapsible";
import {
  Tooltip,
  TooltipContent,
  TooltipProvider,
  TooltipTrigger,
} from "@/components/ui/tooltip";
import { cn } from "@/lib/utils";
import { motion, AnimatePresence } from "framer-motion";
import { Button } from "@/components/ui/button";

import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useToast } from "@/hooks/use-toast";
import { useAuth } from "@/hooks/use-auth";
import { usePWAInstall } from "@/hooks/use-pwa-install";

import { TopBar, MobileSidebarMenu, SHOW_TOP_BAR } from "./TopBar";
import { CtProvider, useCt } from "@/hooks/use-ct-context";
import { NotificationCenter } from "./NotificationCenter";
import { PWAInstallBanner } from "./PWAInstallBanner";
import { PwaBranding } from "./PwaBranding";
import { SidebarCtBrand } from "./sidebar/SidebarCtBrand";
import { HideValuesToggle } from "./HideValuesToggle";
import { HideValuesProvider } from "@/hooks/use-hide-values";
function matchesNavRole(itemRole: string | undefined, userRole: string): boolean {
  if (!itemRole) return true;
  if (itemRole === "admin") return userRole === "admin";
  return itemRole === userRole;
}

const navItems: Array<{
  href: string;
  icon: LucideIcon;
  label: string;
  role?: string;
  subItems?: Array<{ href: string; label: string; icon: LucideIcon }>;
}> = [
  { href: "/", icon: Home, label: "Resumo" },
  { href: "/veiculos", icon: Car, label: "Veículos", role: "admin" },
  { href: "/clientes", icon: Users, label: "Clientes", role: "admin" },
  { href: "/financeiro", icon: Wallet, label: "Financeiro", role: "admin" },
  { href: "/configuracoes", icon: Settings, label: "Configurações" },
];

interface SidebarContentProps {
  isCollapsed?: boolean;
  onToggle?: () => void;
  isMobile?: boolean;
  onItemClick?: () => void;
  ct?: { name?: string };
}

const SIDEBAR_EXPANDED = "w-72";
const SIDEBAR_COLLAPSED = "w-20";

function SidebarContent({
  isCollapsed,
  onToggle,
  isMobile,
  onItemClick,
  ct,
}: SidebarContentProps) {
  const [location, setLocation] = useLocation();
  const { user, logout } = useAuth();
  const { isInstallable, handleInstall } = usePWAInstall();

  const userRole = user?.role ?? "";
  const installLabel = ct?.name?.trim()
    ? `Instalar ${ct.name.trim().toUpperCase()}`
    : "Instalar app";
  const filteredNavItems = userRole
    ? navItems
        .filter((item) => matchesNavRole(item.role, userRole))
        .map((item) =>
          item.subItems
            ? {
                ...item,
                subItems: item.subItems.filter((sub) =>
                  matchesNavRole(
                    "role" in sub ? (sub.role as string | undefined) : undefined,
                    userRole,
                  ),
                ),
              }
            : item,
        )
        .filter((item) => !item.subItems || item.subItems.length > 0)
    : [];

  const NavItem = ({ item, isSubItem = false }: { item: (typeof navItems)[number]; isSubItem?: boolean }) => {
    const currentPath = window.location.pathname;
    const currentSearch = window.location.search;
    const fullLocation = currentPath + currentSearch;

    const isPathActive = (href: string, exact = false) => {
      if (!href) return false;
      if (href.includes("?")) {
        return fullLocation === href || fullLocation.startsWith(href + "&");
      }
      if (currentPath === href) return true;
      // Subitens compartilham prefixo (ex.: /patrocinadores vs /patrocinadores/pagamentos)
      if (exact || isSubItem) return false;
      return href !== "/" && currentPath.startsWith(`${href}/`);
    };

    const isChildActive = item.subItems?.some((sub) => {
      if (!sub.href) return false;
      if (sub.href.includes("?")) {
        return fullLocation === sub.href || fullLocation.startsWith(sub.href + "&");
      }
      return currentPath === sub.href;
    });
    const isActive = isPathActive(item.href ?? "") || isChildActive;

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

    const isLeafActive = Boolean(isActive && (!item.subItems || isSubItem));
    const isGroupActive = Boolean(isActive && item.subItems && !isSubItem);

    const content = (
      <div
        className={cn(
          "flex items-center gap-2.5 rounded-lg cursor-pointer transition-all duration-200 relative group min-w-0 max-w-full",
          isCollapsed && !isMobile
            ? cn(
                "justify-center",
                isLeafActive || isGroupActive ? "p-3" : "px-0 py-2",
              )
            : isLeafActive
              ? "px-3.5 py-2.5"
              : "px-3 py-2.5",
          isSubItem && !isCollapsed && !isLeafActive && "py-1.5 pr-2 pl-2.5",
          isSubItem && !isCollapsed && isLeafActive && "px-3.5 py-2.5",
          isLeafActive && "nav-active-glow text-white shadow-md shadow-primary/10",
          isGroupActive &&
            "bg-primary/10 text-primary border border-primary/20 shadow-sm",
          !isLeafActive &&
            !isGroupActive &&
            "text-sidebar-foreground/65 hover:text-sidebar-foreground hover:bg-sidebar-accent/70",
          isSubItem && "text-xs font-medium",
          !isSubItem && "text-sm font-semibold tracking-wide",
        )}
        data-testid={`nav-${item.label.toLowerCase()}`}
        onClick={handleItemClick}
      >
        {isLeafActive && !isCollapsed && (
          <span
            className={cn(
              "absolute top-1/2 -translate-y-1/2 w-0.5 h-5 rounded-full bg-white/90 shadow-[0_0_8px_rgba(255,255,255,0.6)]",
              isSubItem ? "left-0" : "left-1",
            )}
          />
        )}
        <item.icon
          className={cn(
            isSubItem ? "w-4 h-4" : "w-5 h-5",
            "shrink-0 transition-colors duration-200",
            isCollapsed && !isMobile && "w-5 h-5",
            isLeafActive && "text-white",
            isGroupActive && "text-primary",
            !isLeafActive && !isGroupActive && "text-sidebar-foreground/45 group-hover:text-primary",
          )}
        />
        {!isCollapsed && (
          <span className="whitespace-nowrap truncate flex-1">{item.label}</span>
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
                <p className="px-3 py-2 text-xs font-bold text-muted-foreground uppercase tracking-widest border-b border-border/50 mb-1">
                  {item.label}
                </p>
                {item.subItems.map((sub) => (
                  <Link key={sub.href} href={sub.href} onClick={onItemClick}>
                    <div
                      className={cn(
                        "flex items-center gap-2 rounded-lg text-xs font-semibold transition-all cursor-pointer group",
                        isPathActive(sub.href, true)
                          ? "nav-active-glow text-white px-3 py-2"
                          : "text-sidebar-foreground/70 hover:text-sidebar-foreground hover:bg-sidebar-accent/80 pl-3 pr-2 py-1.5",
                      )}
                    >
                      <sub.icon
                        className={cn(
                          "w-4 h-4 shrink-0",
                          isPathActive(sub.href, true)
                            ? "text-white"
                            : "text-sidebar-foreground/45 group-hover:text-primary",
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
              <NavItem key={sub.href} item={sub as (typeof navItems)[number]} isSubItem />
            ))}
          </CollapsibleContent>
        </Collapsible>
      );
    }

    if (item.href && !item.subItems) {
      const linkBody = (
        <div
          className={cn(
            "flex items-center gap-2.5 rounded-lg cursor-pointer transition-all duration-200 relative group min-w-0 max-w-full",
            isCollapsed && !isMobile
              ? cn("justify-center", isLeafActive ? "p-3" : "px-0 py-2")
              : isLeafActive
                ? "px-3.5 py-2.5"
                : "px-3 py-2.5",
            isLeafActive && "nav-active-glow text-white shadow-md shadow-primary/10",
            !isLeafActive &&
              "text-sidebar-foreground/65 hover:text-sidebar-foreground hover:bg-sidebar-accent/70",
            "text-sm font-semibold tracking-wide",
          )}
          data-testid={`nav-${item.label.toLowerCase()}`}
        >
          {isLeafActive && !isCollapsed && (
            <span className="absolute top-1/2 -translate-y-1/2 left-1 w-0.5 h-5 rounded-full bg-white/90 shadow-[0_0_8px_rgba(255,255,255,0.6)]" />
          )}
          <item.icon
            className={cn(
              "w-5 h-5 shrink-0 transition-colors duration-200",
              isCollapsed && !isMobile && "w-5 h-5",
              isLeafActive && "text-white",
              !isLeafActive && "text-sidebar-foreground/45 group-hover:text-primary",
            )}
          />
          {!isCollapsed && (
            <span className="whitespace-nowrap truncate flex-1">{item.label}</span>
          )}
        </div>
      );

      return (
        <Link
          href={item.href}
          onClick={onItemClick}
          aria-current={isLeafActive ? "page" : undefined}
          className="min-w-0 block"
        >
          {isCollapsed && !isMobile ? (
            <Tooltip delayDuration={0}>
              <TooltipTrigger asChild>{linkBody}</TooltipTrigger>
              <TooltipContent side="right" className="font-semibold">
                {item.label}
              </TooltipContent>
            </Tooltip>
          ) : (
            linkBody
          )}
        </Link>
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
              : "items-center justify-between gap-1.5",
          )}
        >
          <SidebarCtBrand isCollapsed={isCollapsed} isMobile={isMobile} />
          <div className="flex shrink-0 items-center gap-0.5">
            <HideValuesToggle className="h-8 w-8 shrink-0 text-sidebar-foreground/70 hover:text-sidebar-foreground" />
            <NotificationCenter triggerClassName="h-8 w-8 shrink-0" />
          </div>
        </div>
      </div>

      {!isCollapsed && (
        <div className="px-3 pb-2 flex items-center gap-2 min-w-0">
          <div className="flex-1 h-px bg-sidebar-border/80" />
          <div className="flex-1 h-px bg-sidebar-border/80" />
        </div>
      )}

      <nav className="flex-1 min-h-0 min-w-0 px-2.5 pt-0.5 pb-3 space-y-0.5 overflow-y-auto overflow-x-hidden scrollbar-none">
        {filteredNavItems.map((item) => (
          <NavItem key={item.label} item={item} />
        ))}
      </nav>

      {isInstallable && (
        <div className="px-2.5 pb-2">
          <button
            type="button"
            onClick={handleInstall}
            aria-label={installLabel}
            className={cn(
              "w-full flex items-center gap-2.5 rounded-xl text-white transition-all btn-primary-glow bg-primary hover:bg-primary/90 active:scale-[0.98]",
              isCollapsed && !isMobile ? "justify-center p-2.5" : "px-3.5 py-3",
            )}
          >
            <Download
              className={cn(
                "w-5 h-5 shrink-0",
                isCollapsed && !isMobile && "w-5 h-5",
              )}
            />
            {!isCollapsed && (
              <span className="text-sm font-semibold truncate">{installLabel}</span>
            )}
          </button>
        </div>
      )}

      {!isMobile && (
        <div className="shrink-0 p-3.5 border-t border-sidebar-border/60 flex gap-2">
          <button
            type="button"
            onClick={onToggle}
            className={cn(
              "flex-1 flex items-center gap-2 rounded-xl text-sidebar-foreground/55 hover:text-sidebar-foreground hover:bg-sidebar-accent/60 transition-all group border border-transparent hover:border-sidebar-border/50",
              isCollapsed && !isMobile ? "justify-center p-2.5" : "px-3.5 py-2.5",
            )}
            aria-label={isCollapsed ? "Expandir menu" : "Recolher menu"}
          >
            {isCollapsed ? (
              <ChevronRight className="w-5 h-5 group-hover:text-primary transition-colors" />
            ) : (
              <>
                <ChevronLeft className="w-5 h-5 group-hover:text-primary transition-colors" />
                <span className="text-sm font-semibold">Recolher</span>
              </>
            )}
          </button>
          <button
            type="button"
            onClick={() => logout()}
            className={cn(
              "flex-1 flex items-center gap-2 rounded-xl text-red-500 hover:text-red-400 hover:bg-red-500/10 transition-all border border-transparent hover:border-red-500/20",
              isCollapsed && !isMobile ? "justify-center p-2.5" : "px-3.5 py-2.5",
            )}
            aria-label="Sair da conta"
          >
            <LogOut className="w-5 h-5 shrink-0" />
            {!isCollapsed && (
              <span className="text-sm font-semibold">Sair</span>
            )}
          </button>
        </div>
      )}
    </div>
  );
}

function OnboardingBanner() {
  return null;
}

function MobileLayoutHeader() {
  return (
    <header className="md:hidden sticky top-0 z-40 flex shrink-0 items-center justify-between gap-1.5 border-b border-border bg-background/90 backdrop-blur-md px-3 py-2 pt-[calc(0.5rem+var(--safe-top,0px))]">
      <SidebarCtBrand isMobile />
      <div className="flex shrink-0 items-center gap-0.5">
        <HideValuesToggle
          showTooltip={false}
          className="h-8 w-8 shrink-0 text-muted-foreground hover:text-foreground"
        />
        <NotificationCenter triggerClassName="h-8 w-8 shrink-0" />
      </div>
    </header>
  );
}

function MobileBottomNav() {
  const [location, setLocation] = useLocation();
  const { user } = useAuth();

  const role = user?.role ?? "";
  const mainItems = [
    { href: "/", icon: Home, label: "Resumo" },
    { href: "/veiculos", icon: Car, label: "Veículos", role: "admin" },
    { href: "/clientes", icon: Users, label: "Clientes", role: "admin" },
    { href: "/financeiro", icon: Wallet, label: "Financeiro", role: "admin" },
    { href: "/configuracoes", icon: Settings, label: "Configurações" },
  ].filter((item) => matchesNavRole(item.role, role));

  const compactNav = mainItems.length >= 5;

  return (
    <div className="mobile-bottom-nav md:hidden fixed bottom-0 left-0 right-0 z-50 px-4 pt-2 pointer-events-none pb-[calc(2rem+var(--safe-bottom))]">
      <div className="mx-auto max-w-md w-full bg-background/90 backdrop-blur-2xl border border-white/5 rounded-[2.5rem] shadow-[0_20px_50px_rgba(0,0,0,0.5)] flex items-center justify-between px-1.5 py-2 pointer-events-auto">
        {mainItems.map((item) => {
          const isActive =
            location === item.href || location.startsWith(`${item.href}/`);
          return (
            <button
              key={item.href}
              type="button"
              onClick={() => setLocation(item.href)}
              aria-label={item.label}
              aria-current={isActive ? "page" : undefined}
              className="relative flex flex-col items-center justify-center flex-1 min-w-0 py-1 transition-all duration-300"
            >
              <div className={cn(
                "relative rounded-2xl transition-all duration-500",
                compactNav ? "p-2" : "p-2.5",
                isActive ? "text-primary" : "text-slate-500"
              )}>
                {isActive && (
                  <motion.div
                    layoutId="nav-pill"
                    className="absolute inset-0 bg-primary/10 rounded-2xl"
                    transition={{ type: "spring", bounce: 0.25, duration: 0.5 }}
                  />
                )}
                <item.icon className={cn(
                  "transition-all duration-500",
                  compactNav ? "w-5 h-5" : "w-6 h-6",
                  isActive ? "scale-110 drop-shadow-[0_0_8px_rgba(201,168,76,0.4)]" : "scale-100"
                )} />
              </div>
              <AnimatePresence>
                {isActive && (
                  <motion.span
                    initial={{ opacity: 0, scale: 0.8 }}
                    animate={{ opacity: 1, scale: 1 }}
                    exit={{ opacity: 0, scale: 0.8 }}
                    className="text-[9px] font-black text-primary mt-0.5 uppercase tracking-tighter italic truncate"
                  >
                    {item.label}
                  </motion.span>
                )}
              </AnimatePresence>
            </button>
          );
        })}
      </div>
    </div>
  );
}

function LayoutInner({ children }: { children: React.ReactNode }) {
  const [location, setLocation] = useLocation();
  const mainScrollRef = useRef<HTMLElement>(null);
  const { token, user } = useAuth();
  const { toast } = useToast();
  const { myCT } = useCt();
  const [isCollapsed, setIsCollapsed] = useState(() => {
    if (typeof window !== "undefined") {
      const saved = localStorage.getItem("sidebar-collapsed");
      return saved === "true";
    }
    return false;
  });

  useEffect(() => {
    localStorage.setItem("sidebar-collapsed", String(isCollapsed));
  }, [isCollapsed]);

  useEffect(() => {
    mainScrollRef.current?.scrollTo({ top: 0, left: 0 });
  }, [location]);

  const toggleSidebar = () => setIsCollapsed(!isCollapsed);
  const isKioskMode =
    location === "/presenca" || location === "/telao-patrocinadores";
  const isOnboardingPage = location === "/onboarding";

  const sidebarProps = {
    ct: myCT ?? undefined,
  };

  if (isKioskMode || isOnboardingPage) {
    return (
      <main
        className={cn(
          "h-screen w-screen overflow-hidden",
          isOnboardingPage ? "bg-background" : "bg-[#0B0D0F]",
        )}
      >
        {children}
      </main>
    );
  }

  return (
    <TooltipProvider>
      <PwaBranding />
      <div className="h-screen flex flex-row bg-background w-full overflow-hidden selection:bg-primary/30">
        <aside
            className={cn(
              "hidden md:flex md:flex-col shrink-0 overflow-hidden transition-all duration-300 ease-in-out h-full shadow-[4px_0_24px_rgba(0,0,0,0.1)]",
              isCollapsed ? SIDEBAR_COLLAPSED : SIDEBAR_EXPANDED,
            )}
          >
            <SidebarContent
              isCollapsed={isCollapsed}
              onToggle={toggleSidebar}
              {...sidebarProps}
            />
          </aside>

        <div className="flex flex-col flex-1 min-w-0 h-full relative overflow-hidden">
          {SHOW_TOP_BAR && (
            <TopBar>
              {(onClose) => (
                <SidebarContent isMobile onItemClick={onClose} {...sidebarProps} />
              )}
            </TopBar>
          )}

          <OnboardingBanner />

          <MobileLayoutHeader />

          <main
            ref={mainScrollRef}
            className="flex-1 min-w-0 overflow-y-auto overflow-x-hidden transition-all duration-300 ease-in-out min-h-0 p-4 pb-[calc(10rem+var(--safe-bottom))] md:p-6 md:pb-6"
          >
            {children}
          </main>

          <PWAInstallBanner />
          <MobileBottomNav />
        </div>
      </div>
    </TooltipProvider>
  );
}

export function Layout({ children }: { children: React.ReactNode }) {
  return (
    <CtProvider>
      <HideValuesProvider>
        <LayoutInner>{children}</LayoutInner>
      </HideValuesProvider>
    </CtProvider>
  );
}
