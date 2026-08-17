import React, { useCallback, useEffect, useState } from "react";
import { useLocation } from "wouter";
import {
  Home,
  Users,
  Tag,
  Settings,
  Wallet,
  Layers,
  UserCheck,
  MoreHorizontal,
  Clock,
  CalendarDays,
  ShoppingBag,
  Megaphone,
  LogOut,
  User,
} from "lucide-react";
import type { LucideIcon } from "lucide-react";
import { motion, AnimatePresence } from "framer-motion";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuLabel,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { cn } from "@/lib/utils";
import { useAuth } from "@/hooks/use-auth";
import { useCt } from "@/hooks/use-ct-context";
import { useMobileCtContext } from "@/providers/MobileCtProvider";
import { isNativeApp } from "@/lib/platform";
import {
  resolveMobileBottomNav,
  isMobileNavItemActive,
  groupOverflowNavItems,
  getMobileNavDensity,
} from "@/lib/mobile-nav-config";
import { springNav } from "@/lib/motion";
import type { MobileNavItem } from "@/lib/mobile-nav-config";
import type { MobileNavIconKey } from "@/lib/mobile-nav-icons";
import { InstalledAppQuickCreate } from "@/components/quick-create/InstalledAppQuickCreate";
import { hapticLight } from "@/lib/haptics";
import { useAppShellLayout } from "@/hooks/use-app-shell-layout";
import { prefetchRouteWhenVisible } from "@/lib/routePrefetch";
import { useAdminNavDataPrefetch } from "@/hooks/use-admin-nav-data-prefetch";

const MOBILE_NAV_ICONS: Record<MobileNavIconKey, LucideIcon> = {
  home: Home,
  users: Users,
  layers: Layers,
  wallet: Wallet,
  more: MoreHorizontal,
  tag: Tag,
  clock: Clock,
  calendar: CalendarDays,
  settings: Settings,
  "shopping-bag": ShoppingBag,
  megaphone: Megaphone,
  "user-check": UserCheck,
  user: User,
};

export type MobileBottomNavProps = {
  showQuickCreate: boolean;
  quickCreateMenuOpen: boolean;
  onQuickCreateMenuOpenChange: (open: boolean) => void;
};

export function MobileBottomNav({
  showQuickCreate,
  quickCreateMenuOpen,
  onQuickCreateMenuOpenChange,
}: MobileBottomNavProps) {
  const [location, setLocation] = useLocation();
  const [overflowMenuOpen, setOverflowMenuOpen] = useState(false);
  const { user, logout } = useAuth();
  const { myCT, betaFlags } = useCt();
  const mobileCtx = useMobileCtContext();
  const { hideDesktopSidebar } = useAppShellLayout();
  const { prefetchRoute } = useAdminNavDataPrefetch();

  const { primaryItems, overflowItems } = resolveMobileBottomNav(user?.role, betaFlags, myCT);

  // Temporary debug logs
  console.log("🔍 Mobile Nav Debug:");
  console.log("- User role:", user?.role);
  console.log("- Beta flags:", betaFlags);
  console.log("- Primary items:", primaryItems);
  console.log("- Overflow items (full):", overflowItems);
  console.log(
    "- Overflow item labels:",
    overflowItems.map((i) => i.label),
  );

  const totalSlots =
    primaryItems.length + (overflowItems.length > 0 ? 1 : 0) + (showQuickCreate ? 1 : 0);
  const density = getMobileNavDensity(totalSlots);
  const showLabels = density === "comfortable";
  const iconSizeClass =
    density === "dense" ? "w-6 h-6" : density === "compact" ? "w-6 h-6" : "w-7 h-7";
  const iconPadClass = density === "dense" ? "p-2" : density === "compact" ? "p-2.5" : "p-3";
  const groupedOverflow = groupOverflowNavItems(overflowItems);

  useEffect(() => {
    if (quickCreateMenuOpen) {
      setOverflowMenuOpen(false);
    }
  }, [quickCreateMenuOpen]);

  const handleOverflowMenuOpenChange = useCallback(
    (open: boolean) => {
      if (open) {
        onQuickCreateMenuOpenChange(false);
      }
      setOverflowMenuOpen(open);
    },
    [onQuickCreateMenuOpenChange],
  );

  const navigateTo = useCallback(
    (href: string) => {
      void hapticLight();
      setLocation(href);
    },
    [setLocation],
  );

  const handleLogout = useCallback(() => {
    setOverflowMenuOpen(false);
    void hapticLight();
    const doLogout = () => void logout();
    if (isNativeApp() && mobileCtx) {
      void mobileCtx.clearCt().then(doLogout);
    } else {
      doLogout();
    }
  }, [logout, mobileCtx]);

  const isOverflowActive = overflowItems.some((item) => isMobileNavItemActive(location, item));

  const isMoreHighlighted = isOverflowActive || overflowMenuOpen;

  const navButtonClass =
    "relative flex flex-col items-center justify-center flex-1 min-w-0 py-1 transition-all duration-300";

  const renderNavIconButton = (
    key: string,
    icon: LucideIcon,
    label: string,
    isActive: boolean,
    onClick: () => void,
  ) => (
    <motion.button
      key={key}
      type="button"
      ref={(el) => {
        if (el) prefetchRouteWhenVisible(key, el, prefetchRoute);
      }}
      onMouseEnter={() => prefetchRoute(key)}
      onClick={onClick}
      className={navButtonClass}
      whileTap={{ scale: 0.95 }}
      transition={springNav}
    >
      <div
        className={cn(
          "relative rounded-2xl transition-all duration-500",
          iconPadClass,
          isActive ? "text-orange-500" : "text-white/38",
        )}
      >
        {isActive && (
          <motion.div
            layoutId="nav-pill"
            className="absolute inset-0 bg-[#FF6D00]/12 rounded-[16px] transition-all duration-500"
            transition={springNav}
          />
        )}
        {React.createElement(icon, {
          className: cn(
            iconSizeClass,
            "transition-all duration-500 relative z-10",
            isActive ? "scale-110 drop-shadow-[0_0_8px_rgba(249,115,22,0.4)]" : "scale-100",
          ),
        })}
      </div>
      <span
        className={cn(
          "text-[10px] tracking-wider mt-1 transition-all duration-300 truncate max-w-full px-0.5",
          isActive ? "font-bold text-orange-500" : "font-medium text-white/38",
        )}
      >
        {label}
      </span>
    </motion.button>
  );

  const renderMoreButtonContent = (isActive: boolean) => (
    <>
      <div
        className={cn(
          "relative rounded-2xl transition-all duration-500",
          iconPadClass,
          isActive ? "text-orange-500" : "text-white/38",
        )}
      >
        {isActive && (
          <motion.div
            layoutId="nav-pill"
            className="absolute inset-0 bg-[#FF6D00]/12 rounded-[16px] transition-all duration-500"
            transition={{ type: "spring", bounce: 0.25, duration: 0.5 }}
          />
        )}
        <MoreHorizontal
          className={cn(
            iconSizeClass,
            "transition-all duration-500 relative z-10",
            isActive ? "scale-110 drop-shadow-[0_0_8px_rgba(249,115,22,0.4)]" : "scale-100",
          )}
        />
      </div>
      <span
        className={cn(
          "text-[10px] tracking-wider mt-1 transition-all duration-300 truncate max-w-full px-0.5",
          isActive ? "font-bold text-orange-500" : "font-medium text-white/38",
        )}
      >
        Mais
      </span>
    </>
  );

  const renderOverflowButton = () => (
    <DropdownMenu open={overflowMenuOpen} onOpenChange={handleOverflowMenuOpenChange}>
      <DropdownMenuTrigger asChild>
        <motion.button
          type="button"
          aria-label="Mais opções"
          className={navButtonClass}
          whileTap={{ scale: 0.95 }}
          transition={springNav}
        >
          {renderMoreButtonContent(isMoreHighlighted)}
        </motion.button>
      </DropdownMenuTrigger>
      <DropdownMenuContent
        side="top"
        align="end"
        sideOffset={12}
        collisionPadding={16}
        className="w-56 border-border bg-popover/95 backdrop-blur-xl"
      >
        <DropdownMenuLabel className="text-[10px] font-bold uppercase tracking-wider text-muted-foreground">
          Mais opções
        </DropdownMenuLabel>
        <DropdownMenuSeparator className="bg-white/10" />
        {groupedOverflow.map((group, groupIndex) => (
          <React.Fragment key={group.category}>
            {groupIndex > 0 && <DropdownMenuSeparator className="bg-white/10" />}
            <DropdownMenuLabel className="text-[9px] font-bold uppercase tracking-widest text-orange-500/80 py-1">
              {group.label}
            </DropdownMenuLabel>
            {group.items.map((item) => {
              const Icon = MOBILE_NAV_ICONS[item.iconKey];
              return (
                <DropdownMenuItem
                  key={item.id}
                  onClick={() => {
                    setOverflowMenuOpen(false);
                    navigateTo(item.href);
                  }}
                  className="gap-2 cursor-pointer focus:bg-orange-500/10 focus:text-orange-400"
                >
                  <Icon className="w-4 h-4 text-orange-500" />
                  {item.label}
                </DropdownMenuItem>
              );
            })}
          </React.Fragment>
        ))}
        <DropdownMenuSeparator className="bg-white/10" />
        <DropdownMenuItem
          onClick={handleLogout}
          className="gap-2 cursor-pointer text-red-500 focus:bg-red-500/10 focus:text-red-400"
        >
          <LogOut className="w-4 h-4" />
          Sair
        </DropdownMenuItem>
      </DropdownMenuContent>
    </DropdownMenu>
  );

  const renderNavItem = (item: MobileNavItem) =>
    renderNavIconButton(
      item.href,
      MOBILE_NAV_ICONS[item.iconKey],
      item.label,
      isMobileNavItemActive(location, item),
      () => navigateTo(item.href),
    );

  const itemsToRender = [
    ...primaryItems.map(renderNavItem),
    ...(overflowItems.length > 0 ? [renderOverflowButton()] : []),
  ];

  const leftCount = Math.floor(itemsToRender.length / 2);
  const leftHalf = itemsToRender.slice(0, leftCount);
  const rightHalf = itemsToRender.slice(leftCount);

  return (
    <div
      className={cn(
        "fixed bottom-0 left-0 right-0 z-50 px-5 pt-1 pointer-events-none",
        isNativeApp() ? "pb-safe-nav-native" : "pb-safe-min-md",
        !hideDesktopSidebar && "md:hidden",
      )}
    >
      <div
        className={cn(
          "mx-auto max-w-md w-full pointer-events-auto flex items-center justify-between",
          "h-[72px] bg-[#161616]/85 backdrop-blur-[12px] border border-white/[0.06] rounded-[24px] shadow-[0_10px_20px_rgba(0,0,0,0.35)] px-4 mb-3",
        )}
      >
        {showQuickCreate ? (
          <>
            {leftHalf}
            <InstalledAppQuickCreate
              variant="floating-orange"
              density={density}
              menuOpen={quickCreateMenuOpen}
              onMenuOpenChange={onQuickCreateMenuOpenChange}
            />
            {rightHalf}
          </>
        ) : (
          <>{itemsToRender}</>
        )}
      </div>
    </div>
  );
}
