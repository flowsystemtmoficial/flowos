import { useState, useEffect, useRef, lazy, Suspense } from "react";
import { useLocation } from "wouter";
import { Rocket, ArrowRight } from "lucide-react";
import { TooltipProvider } from "@/components/ui/tooltip";
import { cn } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { useToast } from "@/hooks/use-toast";
import { useAuth } from "@/hooks/use-auth";
import { useIsMobile } from "@/hooks/use-mobile";
import { isNativeApp } from "@/lib/platform";
import { NativeNavigationProvider } from "@/providers/NativeNavigationProvider";
import { RouteContent } from "@/components/layout/RouteContent";
import { isMembersSubPagePath, isMembersPath } from "@/lib/membersRoutes";
import { isAcademiaSubPagePath, isAcademiaPath } from "@/lib/academiaRoutes";
import { isStudentStorePath, isAdminStoreSubPagePath } from "@/lib/storeRoutes";
import { isMarketingSubPagePath } from "@/lib/marketingRoutes";
import { isNotificationsInboxPath } from "@/lib/notificationRoutes";
import { MOBILE_BOTTOM_NAV_CONTENT_PADDING_CLASS } from "@/lib/mobile-nav-config";
import { TopBar, SHOW_TOP_BAR } from "./TopBar";
import { CtProvider, useCt } from "@/hooks/use-ct-context";
import { OnboardingHintProvider, useOnboardingHintContext } from "@/hooks/onboarding-hint-context";
import { InstalledAppQuickCreate } from "@/components/quick-create/InstalledAppQuickCreate";
import { useAppShellLayout } from "@/hooks/use-app-shell-layout";
import { SIDEBAR_COLLAPSED, SIDEBAR_EXPANDED } from "@/components/layout/SidebarDesktop";
import { AdminShellProvider } from "@/providers/AdminShellProvider";

const MobileBottomNav = lazy(() =>
  import("@/components/layout/MobileBottomNav").then((m) => ({
    default: m.MobileBottomNav,
  })),
);

const SidebarDesktop = lazy(() =>
  import("@/components/layout/SidebarDesktop").then((m) => ({
    default: m.SidebarDesktop,
  })),
);

function OnboardingBanner() {
  const { user } = useAuth();
  const [location, setLocation] = useLocation();
  const onboardingHint = useOnboardingHintContext();

  if (
    user?.role !== "admin" ||
    location === "/onboarding" ||
    location === "/presenca" ||
    location === "/telao-patrocinadores" ||
    !onboardingHint?.showOnboardingBanner
  ) {
    return null;
  }

  return (
    <div className="md:hidden bg-orange-500/10 border-b border-orange-500/20 px-4 py-2 flex items-center justify-between gap-4 overflow-hidden animate-in fade-in slide-in-from-top-2 duration-300">
      <div className="flex items-center gap-3">
        <div className="p-1.5 bg-orange-500/20 rounded-lg shrink-0">
          <Rocket className="w-4 h-4 text-orange-500 animate-bounce" />
        </div>
        <div className="flex flex-col sm:flex-row sm:items-center gap-1 sm:gap-2">
          <p className="text-xs font-bold text-foreground uppercase tracking-tight">
            Configuração Pendente
          </p>
          <span className="hidden sm:inline text-muted-foreground/30">•</span>
          <p className="text-[10px] sm:text-xs text-muted-foreground">
            Seu Unidade ainda não está 100% pronto para receber alunos.
          </p>
        </div>
      </div>
      <Button
        size="sm"
        onClick={() => setLocation("/onboarding")}
        className="h-8 bg-orange-600 hover:bg-orange-500 text-white text-[10px] font-black uppercase tracking-widest rounded-full shadow-[0_0_15px_rgba(249,115,22,0.3)] shrink-0"
      >
        Concluir Configuração
        <ArrowRight className="w-3 h-3 ml-1.5" />
      </Button>
    </div>
  );
}

function LayoutInner({ children }: { children: React.ReactNode }) {
  const [location, setLocation] = useLocation();
  const mainScrollRef = useRef<HTMLElement>(null);
  const { user } = useAuth();
  const { toast } = useToast();
  const { myCT, betaFlags } = useCt();
  const onboardingHint = useOnboardingHintContext();
  const isMobile = useIsMobile();
  const nativeApp = isNativeApp();
  const { hideDesktopSidebar } = useAppShellLayout();
  const usesFloatingBottomNav = isMobile || hideDesktopSidebar;
  const isAdmin = user?.role === "admin";
  const showQuickCreateInNav = isAdmin && usesFloatingBottomNav;
  const showQuickCreateFab = isAdmin && !isMobile;
  const [quickCreateMenuOpen, setQuickCreateMenuOpen] = useState(false);

  useEffect(() => {
    const params = new URLSearchParams(window.location.search);
    const isFirstAccess = params.get("firstAccess") === "true";

    if (
      user?.role === "admin" &&
      onboardingHint?.showOnboardingBanner &&
      isFirstAccess &&
      location !== "/onboarding"
    ) {
      setLocation("/onboarding");
    }
  }, [onboardingHint?.showOnboardingBanner, toast, user?.role, location, setLocation]);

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

  const toggleSidebar = () => setIsCollapsed(!isCollapsed);
  const isKioskMode = location === "/presenca" || location === "/telao-patrocinadores";
  const isOnboardingPage = location === "/onboarding";
  const isNotificationsPage = isNotificationsInboxPath(location);
  const hideTopBarOnMobile =
    isMobile &&
    (isMembersPath(location) ||
      isAcademiaPath(location) ||
      isStudentStorePath(location) ||
      isAdminStoreSubPagePath(location) ||
      isMarketingSubPagePath(location) ||
      isNotificationsPage ||
      (location === "/" && user?.role === "admin"));
  const mobileTopBarScrollsWithContent = isMobile && SHOW_TOP_BAR && !hideTopBarOnMobile;

  /** Mobile layout with bottom nav. Native app locks viewport; mobile browser uses window scroll (DevTools + touch). */
  const useMobileScrollShell =
    usesFloatingBottomNav && !isOnboardingPage && !(isNotificationsPage && isMobile);
  const useNativeScrollShell = useMobileScrollShell && nativeApp;
  const useMobileWebLayout = useMobileScrollShell && !nativeApp;

  useEffect(() => {
    if (useMobileWebLayout) {
      window.scrollTo({ top: 0, left: 0 });
    } else {
      mainScrollRef.current?.scrollTo({ top: 0, left: 0 });
    }
  }, [location, useMobileWebLayout]);

  useEffect(() => {
    document.body.removeAttribute("data-scroll-locked");
    const lockBody = useNativeScrollShell;
    document.documentElement.style.overflow = lockBody ? "hidden" : "";
    document.body.style.overflow = lockBody ? "hidden" : "";
    return () => {
      document.documentElement.style.overflow = "";
      document.body.style.overflow = "";
    };
  }, [location, useNativeScrollShell]);

  const sidebarProps = {
    unidade: myCT ?? undefined,
    betaFlags,
  };

  if (isKioskMode) {
    return <main className="h-screen w-screen overflow-hidden bg-[#0B0D0F]">{children}</main>;
  }

  const contentAreaClass = isOnboardingPage
    ? "flex flex-col flex-1 min-h-0"
    : isNotificationsPage && isMobile
      ? `${MOBILE_BOTTOM_NAV_CONTENT_PADDING_CLASS} flex flex-col flex-1 min-h-0 overflow-hidden`
      : cn(
          "px-4 pt-4",
          usesFloatingBottomNav && MOBILE_BOTTOM_NAV_CONTENT_PADDING_CLASS,
          hideDesktopSidebar ? "md:px-6 md:pt-6" : "md:p-6",
        );

  const routeKey = location.split("?")[0] ?? location;

  const pageBody = (
    <>
      {mobileTopBarScrollsWithContent && (
        <TopBar scrollWithContent>
          {(onClose) => (
            <Suspense fallback={null}>
              <SidebarDesktop isMobile onItemClick={onClose} {...sidebarProps} />
            </Suspense>
          )}
        </TopBar>
      )}
      <div className={contentAreaClass}>
        <RouteContent routeKey={routeKey}>{children}</RouteContent>
      </div>
    </>
  );

  const floatingChrome = (
    <>
      <Suspense fallback={null}>
        <MobileBottomNav
          showQuickCreate={showQuickCreateInNav}
          quickCreateMenuOpen={quickCreateMenuOpen}
          onQuickCreateMenuOpenChange={setQuickCreateMenuOpen}
        />
      </Suspense>
      {showQuickCreateFab && (
        <InstalledAppQuickCreate
          variant="fab"
          menuOpen={quickCreateMenuOpen}
          onMenuOpenChange={setQuickCreateMenuOpen}
        />
      )}
    </>
  );

  if (useNativeScrollShell) {
    return (
      <TooltipProvider>
        <div className="fixed inset-0 z-0 flex flex-col overflow-hidden bg-background w-full selection:bg-orange-500/30 h-dvh max-h-dvh pt-safe">
          <OnboardingBanner />
          <main
            ref={mainScrollRef}
            className="scroll-region-mobile flex-1 min-h-0 ambient-glow w-full touch-scroll-y"
          >
            {pageBody}
          </main>
          {floatingChrome}
        </div>
      </TooltipProvider>
    );
  }

  if (useMobileWebLayout) {
    return (
      <TooltipProvider>
        <div className="min-h-dvh bg-background w-full selection:bg-orange-500/30 pt-safe">
          <OnboardingBanner />
          <main ref={mainScrollRef} className="ambient-glow w-full touch-scroll-y">
            {pageBody}
          </main>
          {floatingChrome}
        </div>
      </TooltipProvider>
    );
  }

  return (
    <TooltipProvider>
      <div className="h-screen overflow-hidden flex flex-col bg-background w-full selection:bg-orange-500/30">
        <div className="flex flex-row flex-1 min-h-0 overflow-hidden">
          {!hideDesktopSidebar && (
            <aside
              className={cn(
                "hidden md:flex md:flex-col shrink-0 overflow-hidden transition-all duration-300 ease-in-out h-full shadow-[4px_0_24px_rgba(0,0,0,0.1)]",
                isCollapsed ? SIDEBAR_COLLAPSED : SIDEBAR_EXPANDED,
              )}
            >
              <Suspense
                fallback={
                  <div className="h-full w-full bg-sidebar/95 animate-pulse border-r border-sidebar-border" />
                }
              >
                <SidebarDesktop
                  isCollapsed={isCollapsed}
                  onToggle={toggleSidebar}
                  {...sidebarProps}
                />
              </Suspense>
            </aside>
          )}

          <div className="flex flex-col flex-1 min-w-0 h-full relative overflow-hidden">
            <OnboardingBanner />

            <main
              ref={mainScrollRef}
              className={cn(
                "scroll-region flex-1 overflow-y-auto ambient-glow transition-all duration-300 ease-in-out min-h-0",
                isOnboardingPage && "overflow-hidden flex flex-col min-h-0",
                isNotificationsPage && isMobile && "flex flex-col min-h-0 overflow-hidden",
              )}
            >
              {pageBody}
            </main>

            {floatingChrome}
          </div>
        </div>
      </div>
    </TooltipProvider>
  );
}

export function Layout({ children }: { children: React.ReactNode }) {
  return (
    <AdminShellProvider>
      <CtProvider>
        <OnboardingHintProvider>
          <NativeNavigationProvider>
            <LayoutInner>{children}</LayoutInner>
          </NativeNavigationProvider>
        </OnboardingHintProvider>
      </CtProvider>
    </AdminShellProvider>
  );
}
