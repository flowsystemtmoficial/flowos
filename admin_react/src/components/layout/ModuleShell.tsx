import type { ReactNode } from "react";
import { Link } from "wouter";
import { motion } from "framer-motion";
import type { LucideIcon } from "lucide-react";
import { cn } from "@/lib/utils";
import { moduleTabSpring } from "@/lib/motion";
import { FadeIn } from "@/components/motion/FadeIn";
import { TabPanel } from "@/components/motion/TabPanel";
import { useInstalledApp } from "@/hooks/use-installed-app";

export type ModuleTab<T extends string = string> = {
  id: T;
  label: string;
  shortLabel: string;
  href: string;
  icon: LucideIcon;
  activeClass?: string;
};

const DEFAULT_ACTIVE_CLASS = "bg-orange-500/15 text-orange-400 border-orange-500/30";

export type ModuleShellProps<T extends string = string> = {
  title?: string;
  subtitle?: ReactNode;
  icon?: LucideIcon;
  activeTab?: T;
  tabs?: ModuleTab<T>[];
  overview?: ReactNode;
  headerActions?: ReactNode;
  headerBanner?: ReactNode;
  alert?: ReactNode;
  activeStat?: string;
  children: ReactNode;
  footer?: ReactNode;
  contentHeader?: { title: string; description: string; icon?: LucideIcon };
  sidebar?: ReactNode;
  isLoading?: boolean;
  loadingFallback?: ReactNode;
  className?: string;
  contentClassName?: string;
  tabLayoutId?: string;
  mobileTabCols?: 2 | 3 | 4;
  /** When set, tab bar uses this visibility class (e.g. md:hidden for rail layouts). */
  tabsClassName?: string;
  /** Render tabs above sidebar/content split (settings mobile pills). */
  tabsBeforeSidebar?: boolean;
  /** grid = equal columns on mobile; scroll = horizontal scroll (many tabs). */
  tabsLayout?: "grid" | "scroll";
  /** Hide title/header block on mobile (e.g. when TopBar already shows context). */
  compactMobile?: boolean;
  /** Hide only the title/icon/subtitle block on mobile; keeps overview and tabs visible. */
  hideHeaderOnMobile?: boolean;
};

export function ModuleShell<T extends string = string>({
  title,
  subtitle,
  icon: Icon,
  activeTab,
  tabs,
  overview,
  headerActions,
  headerBanner,
  alert,
  activeStat,
  children,
  footer,
  contentHeader,
  sidebar,
  isLoading,
  loadingFallback,
  className,
  contentClassName,
  tabLayoutId = "module-tab",
  mobileTabCols = 3,
  tabsClassName,
  tabsBeforeSidebar = false,
  tabsLayout = "grid",
  compactMobile = false,
  hideHeaderOnMobile = false,
}: ModuleShellProps<T>) {
  const isInstalled = useInstalledApp();
  const showDefaultHeader = Boolean(title && Icon);
  const ContentIcon = contentHeader?.icon ?? Icon;
  const tabGridClass =
    mobileTabCols === 2 ? "grid-cols-2" : mobileTabCols === 4 ? "grid-cols-4" : "grid-cols-3";

  const tabBar =
    tabs && tabs.length > 0 && activeTab ? (
      <div
        className={cn(
          "sticky top-0 z-20 -mx-4 px-4 md:mx-0 md:px-1 py-2 bg-background/80 backdrop-blur-md border-b border-card-border/60 space-y-2",
          tabsClassName,
        )}
      >
        <div
          className={cn(
            tabsLayout === "scroll"
              ? "flex gap-1 overflow-x-auto scrollbar-none snap-x snap-mandatory"
              : cn(
                  "grid gap-1 md:flex md:gap-1 md:overflow-x-auto md:scrollbar-none",
                  tabGridClass,
                ),
          )}
        >
          {tabs.map((tab) => {
            const TabIcon = tab.icon;
            const isActive = activeTab === tab.id;
            return (
              <Link
                key={tab.id}
                href={tab.href}
                className={cn(
                  "min-w-0 md:flex-shrink-0 relative",
                  tabsLayout === "scroll" && "flex-shrink-0 snap-center",
                )}
              >
                <button
                  type="button"
                  className={cn(
                    "relative w-full inline-flex items-center justify-center gap-1 md:gap-2 px-2 py-2.5 md:px-4 md:py-2 rounded-full text-xs md:text-sm font-medium transition-colors min-h-[44px] border",
                    isActive
                      ? (tab.activeClass ?? DEFAULT_ACTIVE_CLASS)
                      : "text-muted-foreground hover:text-foreground hover:bg-muted/40 border-transparent",
                  )}
                >
                  {isActive && (
                    <motion.div
                      layoutId={tabLayoutId}
                      className="absolute inset-0 rounded-full border border-orange-500/20 bg-orange-500/10"
                      transition={moduleTabSpring}
                    />
                  )}
                  <TabIcon className="w-4 h-4 shrink-0 relative z-10" />
                  <span className="truncate md:hidden relative z-10">{tab.shortLabel}</span>
                  <span className="truncate hidden md:inline relative z-10">{tab.label}</span>
                </button>
              </Link>
            );
          })}
        </div>
        {!isInstalled && activeStat && (
          <p className="md:hidden text-xs text-muted-foreground px-0.5 truncate">{activeStat}</p>
        )}
      </div>
    ) : null;

  const mainContent = (
    <>
      {contentHeader && (
        <div className="hidden md:flex items-start gap-3 pb-4 border-b border-card-border/60 mb-5">
          {ContentIcon && (
            <div className="p-2 icon-gradient-orange rounded-xl border border-orange-500/20 shrink-0">
              <ContentIcon className="w-5 h-5 text-orange-500" />
            </div>
          )}
          <div className="min-w-0 space-y-1">
            <h2 className="text-xl font-bold text-foreground">{contentHeader.title}</h2>
            <p className="text-sm text-muted-foreground max-w-2xl">{contentHeader.description}</p>
          </div>
        </div>
      )}

      {isLoading ? (
        loadingFallback
      ) : activeTab ? (
        <TabPanel
          panelKey={activeTab}
          className={cn("flex-1 flex flex-col min-h-0 pb-28 md:pb-6", contentClassName)}
        >
          {children}
          {footer}
        </TabPanel>
      ) : (
        <div className={cn("flex-1 flex flex-col min-h-0 pb-28 md:pb-6", contentClassName)}>
          {children}
          {footer}
        </div>
      )}
    </>
  );

  return (
    <FadeIn ambientGlow className={cn("min-h-full flex flex-col", className)}>
      {showDefaultHeader && (
        <div
          className={cn("pb-3 md:pb-5", (hideHeaderOnMobile || compactMobile) && "hidden md:block")}
        >
          <div className="flex flex-row items-start justify-between gap-3 sm:gap-4">
            <div className="space-y-1 md:space-y-2 min-w-0 flex-1">
              <h1 className="text-xl md:text-2xl font-bold text-foreground flex items-center gap-2 md:gap-3">
                {Icon && (
                  <div className="p-1.5 md:p-2 icon-gradient-orange rounded-xl border border-orange-500/20 shrink-0">
                    <Icon className="w-4 h-4 md:w-5 md:h-5 text-orange-500" />
                  </div>
                )}
                <span className="truncate">{title}</span>
              </h1>
              {subtitle && (
                <div className="hidden md:block text-sm text-muted-foreground max-w-2xl">
                  {subtitle}
                </div>
              )}
              {alert}
            </div>
            {headerActions}
          </div>
        </div>
      )}

      {headerBanner}

      <div
        className={cn("pb-3 md:pb-5 space-y-3 md:space-y-5", compactMobile && "hidden md:block")}
      >
        {overview}

        {tabsBeforeSidebar && tabBar}
        {!sidebar && !tabsBeforeSidebar && tabBar}
      </div>

      {sidebar ? (
        <div className="flex flex-col md:flex-row gap-5 md:gap-6 flex-1 min-h-0">
          {sidebar}
          <div className="flex-1 min-w-0 flex flex-col">
            {!tabsBeforeSidebar && tabBar}
            {mainContent}
          </div>
        </div>
      ) : (
        mainContent
      )}
    </FadeIn>
  );
}
