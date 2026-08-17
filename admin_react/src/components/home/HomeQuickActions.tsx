import { Link } from "wouter";
import type { LucideIcon } from "lucide-react";
import { ArrowUpRight, LayoutGrid } from "lucide-react";
import { cn } from "@/lib/utils";
import { StaggerItem } from "@/components/motion";
import { HomeSection } from "./HomeSection";

export type HomeQuickAction = {
  id: string;
  icon: LucideIcon;
  title: string;
  description: string;
  href?: string;
  onClick?: () => void;
  featured?: boolean;
  accent?: string;
};

type HomeQuickActionsProps = {
  actions: HomeQuickAction[];
  primaryColor?: string;
  showSection?: boolean;
};

export function HomeQuickActions({
  actions,
  primaryColor = "#F97316",
  showSection = true,
}: HomeQuickActionsProps) {
  const grid = (
    <div className="flex gap-3 overflow-x-auto pb-2 -mx-1 px-1 snap-x snap-mandatory scrollbar-none">
      {actions.map((action, index) => {
        const Icon = action.icon;
        const content = (
          <StaggerItem
            index={index}
            className={cn(
              "group relative flex flex-col h-full min-h-[120px] rounded-2xl border border-card-border bg-card p-4 shadow-card card-accent-top transition-all",
              "hover:scale-[1.01] card-hover-glow hover:border-orange-500/30",
              action.featured &&
                "border-orange-500/25 bg-linear-to-br from-orange-500/5 to-transparent",
            )}
          >
            <div
              className={cn(
                "rounded-xl flex items-center justify-center mb-3 border border-border shrink-0",
                action.featured ? "w-12 h-12" : "w-10 h-10",
              )}
              style={{ backgroundColor: `${primaryColor}18` }}
            >
              <Icon
                className={action.featured ? "w-6 h-6" : "w-5 h-5"}
                style={{ color: primaryColor }}
              />
            </div>
            <p
              className={cn(
                "font-bold text-foreground group-hover:text-orange-400 transition-colors",
                action.featured ? "text-base sm:text-lg" : "text-sm",
              )}
            >
              {action.title}
            </p>
            <p
              className={cn(
                "text-muted-foreground mt-1 flex-1",
                action.featured ? "text-xs sm:text-sm line-clamp-3" : "text-[11px] line-clamp-2",
              )}
            >
              {action.description}
            </p>
            <ArrowUpRight className="w-4 h-4 text-orange-500/50 group-hover:text-orange-500 absolute top-4 right-4 opacity-60 group-hover:opacity-100 transition-all" />
          </StaggerItem>
        );

        const wrapperClass = cn(
          "block h-full snap-start shrink-0",
          action.featured ? "w-[188px] sm:w-[220px]" : "w-[168px] sm:w-[200px]",
        );

        if (action.href) {
          return (
            <Link key={action.id} href={action.href} className={wrapperClass}>
              {content}
            </Link>
          );
        }

        return (
          <button
            key={action.id}
            type="button"
            onClick={action.onClick}
            className={cn(wrapperClass, "text-left")}
          >
            {content}
          </button>
        );
      })}
    </div>
  );

  if (!showSection) {
    return grid;
  }

  return (
    <HomeSection
      title="Atalhos do modalidades ativas"
      description="Acesso rápido ao que você usa no dia a dia"
      icon={LayoutGrid}
      iconClassName="bg-orange-500/10 border-orange-500/20 text-orange-500"
    >
      {grid}
    </HomeSection>
  );
}
