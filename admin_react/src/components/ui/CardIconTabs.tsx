import type { LucideIcon } from "lucide-react";
import type { ReactNode } from "react";
import { Link } from "wouter";
import { cn } from "@/lib/utils";

export type CardIconTabAccent = "orange" | "blue" | "yellow" | "green" | "violet" | "red";

export type CardIconTabItem<T extends string = string> = {
  id: T;
  label: string;
  shortLabel: string;
  icon: LucideIcon;
  accent: CardIconTabAccent;
  href?: string;
};

const ACCENT_STYLES: Record<CardIconTabAccent, { iconWrap: string; icon: string }> = {
  orange: {
    iconWrap: "bg-orange-500/10",
    icon: "text-orange-500",
  },
  blue: {
    iconWrap: "bg-blue-500/10",
    icon: "text-blue-400",
  },
  yellow: {
    iconWrap: "bg-yellow-500/10",
    icon: "text-yellow-400",
  },
  green: {
    iconWrap: "bg-green-500/10",
    icon: "text-green-400",
  },
  violet: {
    iconWrap: "bg-violet-500/10",
    icon: "text-violet-400",
  },
  red: {
    iconWrap: "bg-red-500/10",
    icon: "text-red-400",
  },
};

type CardIconTabsProps<T extends string> = {
  items: readonly CardIconTabItem<T>[];
  activeId: T;
  onSelect?: (id: T) => void;
  cols?: 3 | 4 | 5;
  layout?: "grid" | "scroll";
  ariaLabel: string;
  meta?: (item: CardIconTabItem<T>) => ReactNode;
  className?: string;
};

function TabCard<T extends string>({
  tab,
  active,
  onSelect,
  meta,
  cardClassName,
}: {
  tab: CardIconTabItem<T>;
  active: boolean;
  onSelect?: (id: T) => void;
  meta?: ReactNode;
  cardClassName?: string;
}) {
  const Icon = tab.icon;
  const accent = ACCENT_STYLES[tab.accent];

  const content = (
    <>
      <div
        className={cn(
          "w-9 h-9 rounded-xl flex items-center justify-center border shrink-0",
          active
            ? "bg-orange-500/15 border-orange-500/20"
            : cn("bg-muted/30 border-card-border", accent.iconWrap),
        )}
      >
        <Icon className={cn("w-4 h-4", active ? "text-orange-500" : accent.icon)} />
      </div>

      <div className="flex flex-col items-center gap-0.5 min-w-0 w-full">
        <span
          className={cn(
            "text-[10px] md:text-xs text-center leading-tight truncate w-full px-0.5",
            active ? "font-bold text-foreground" : "font-medium text-muted-foreground",
          )}
        >
          <span className="md:hidden">{tab.shortLabel}</span>
          <span className="hidden md:inline">{tab.label}</span>
        </span>
        {meta}
      </div>

      {active && (
        <span
          className="absolute bottom-1.5 left-1/2 -translate-x-1/2 h-1 w-8 rounded-full bg-orange-500"
          aria-hidden
        />
      )}
    </>
  );

  const className = cn(
    "relative flex flex-col items-center justify-center gap-2 w-full",
    "py-3 px-1.5 min-h-[88px] rounded-2xl border transition-all duration-200",
    active
      ? "bg-orange-500/10 border-orange-500/30"
      : "bg-card/40 border-card-border hover:bg-card/60 hover:border-primary/20",
    cardClassName,
  );

  if (tab.href) {
    return (
      <Link href={tab.href} className="min-w-0 shrink-0 snap-center">
        <div
          role="tab"
          aria-selected={active}
          aria-current={active ? "true" : undefined}
          className={className}
        >
          {content}
        </div>
      </Link>
    );
  }

  return (
    <button
      type="button"
      role="tab"
      aria-selected={active}
      aria-current={active ? "true" : undefined}
      onClick={() => onSelect?.(tab.id)}
      className={className}
    >
      {content}
    </button>
  );
}

const GRID_COLS_CLASS: Record<3 | 4 | 5, string> = {
  3: "grid-cols-3",
  4: "grid-cols-4",
  5: "grid-cols-5",
};

export function CardIconTabs<T extends string>({
  items,
  activeId,
  onSelect,
  cols,
  layout = "grid",
  ariaLabel,
  meta,
  className,
}: CardIconTabsProps<T>) {
  const columnCount = cols ?? (items.length <= 3 ? 3 : items.length === 4 ? 4 : 5);

  const scrollCardClass = "min-w-[76px] w-[76px]";

  const tabs = items.map((tab) => (
    <TabCard
      key={tab.id}
      tab={tab}
      active={activeId === tab.id}
      onSelect={onSelect}
      meta={meta?.(tab)}
      cardClassName={layout === "scroll" ? scrollCardClass : undefined}
    />
  ));

  if (layout === "scroll") {
    return (
      <div
        className={cn(
          "flex gap-2 overflow-x-auto scrollbar-none snap-x snap-mandatory pb-0.5",
          className,
        )}
        role="tablist"
        aria-label={ariaLabel}
      >
        {tabs}
      </div>
    );
  }

  return (
    <div
      className={cn("grid gap-2", GRID_COLS_CLASS[columnCount], className)}
      role="tablist"
      aria-label={ariaLabel}
    >
      {tabs}
    </div>
  );
}
