import type { ComponentType, ReactNode } from "react";
import { Link } from "wouter";
import { QrCode, UserPlus, Wallet, UserCheck, Users } from "lucide-react";
import { cn } from "@/lib/utils";
import { HomeSectionLabel, HOME_INTERACTIVE_CARD } from "./HomeSection";

export type HomeQuickAccessTone = "orange" | "red" | "yellow" | "amber";

export type HomeQuickAccessItem = {
  id: string;
  label: string;
  href?: string;
  onClick?: () => void;
  icon: ComponentType<{ className?: string }>;
  tone: HomeQuickAccessTone;
};

type HomeQuickAccessProps = {
  items: HomeQuickAccessItem[];
  className?: string;
};

const toneStyles: Record<HomeQuickAccessTone, { tile: string; iconWrap: string; icon: string }> = {
  orange: {
    tile: "border-orange-500/20 hover:border-orange-500/35",
    iconWrap: "bg-orange-500/10",
    icon: "text-orange-500",
  },
  red: {
    tile: "border-red-500/25 hover:border-red-500/40",
    iconWrap: "bg-red-500/10",
    icon: "text-red-500",
  },
  yellow: {
    tile: "border-yellow-500/20 hover:border-yellow-500/35",
    iconWrap: "bg-yellow-500/10",
    icon: "text-yellow-500",
  },
  amber: {
    tile: "border-amber-500/20 hover:border-amber-500/35",
    iconWrap: "bg-amber-500/10",
    icon: "text-amber-500",
  },
};

function QuickAccessTile({ item, children }: { item: HomeQuickAccessItem; children: ReactNode }) {
  const styles = toneStyles[item.tone];
  const tileClass = cn(
    HOME_INTERACTIVE_CARD,
    "group flex flex-col items-center justify-center gap-3.5",
    "w-full min-h-[6.75rem] sm:min-h-[7.25rem] px-3 py-4 sm:px-4 sm:py-5 hover:scale-[1.01]",
    styles.tile,
  );

  if (item.onClick) {
    return (
      <button type="button" onClick={item.onClick} className={tileClass}>
        {children}
      </button>
    );
  }

  if (item.href) {
    return (
      <Link href={item.href} className={tileClass}>
        {children}
      </Link>
    );
  }

  return <div className={tileClass}>{children}</div>;
}

export function HomeQuickAccess({ items, className }: HomeQuickAccessProps) {
  if (items.length === 0) return null;

  return (
    <section className={cn("space-y-3", className)} aria-label="Acesso rápido">
      <HomeSectionLabel>Acesso rápido</HomeSectionLabel>
      <div className="grid grid-cols-4 gap-2 sm:gap-3">
        {items.map((item) => {
          const Icon = item.icon;
          const styles = toneStyles[item.tone];
          return (
            <QuickAccessTile key={item.id} item={item}>
              <div
                className={cn(
                  "w-10 h-10 rounded-lg flex items-center justify-center border border-border shrink-0",
                  styles.iconWrap,
                )}
              >
                <Icon className={cn("w-5 h-5", styles.icon)} />
              </div>
              <span className="text-[10px] sm:text-[11px] font-bold text-foreground text-center leading-snug px-1.5 group-hover:text-orange-400 transition-colors">
                {item.label}
              </span>
            </QuickAccessTile>
          );
        })}
      </div>
    </section>
  );
}

export const HOME_QUICK_ACCESS_ICONS = {
  portalQr: QrCode,
  financeiro: Wallet,
  novoAluno: UserPlus,
  presenca: UserCheck,
  membros: Users,
} as const;
