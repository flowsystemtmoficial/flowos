import type { ReactNode } from "react";
import type { LucideIcon } from "lucide-react";
import { cn } from "@/lib/utils";

export const HOME_SURFACE_CARD =
  "rounded-2xl border border-card-border bg-card shadow-card card-accent-top";

export const HOME_INTERACTIVE_CARD =
  "rounded-2xl border border-card-border bg-card shadow-card card-accent-top card-hover-glow transition-all";

export function HomeSectionLabel({
  children,
  className,
}: {
  children: ReactNode;
  className?: string;
}) {
  return (
    <p
      className={cn(
        "text-[10px] font-bold uppercase tracking-wider text-muted-foreground",
        className,
      )}
    >
      {children}
    </p>
  );
}

type HomeSectionProps = {
  title: string;
  description?: string;
  icon?: LucideIcon;
  iconClassName?: string;
  action?: ReactNode;
  children: ReactNode;
  className?: string;
};

export function HomeSection({
  title,
  description,
  icon: Icon,
  iconClassName,
  action,
  children,
  className,
}: HomeSectionProps) {
  return (
    <section className={cn("space-y-4", className)}>
      <div className="flex items-start justify-between gap-3">
        <div className="flex items-center gap-2 min-w-0">
          {Icon && (
            <div
              className={cn(
                "p-1.5 rounded-lg border shrink-0",
                iconClassName ?? "bg-orange-500/10 border-orange-500/20",
              )}
            >
              <Icon
                className={cn(
                  "w-3.5 h-3.5",
                  iconClassName?.includes("text-") ? "" : "text-orange-500",
                )}
              />
            </div>
          )}
          <div className="min-w-0">
            <h2 className="text-sm font-bold text-foreground">{title}</h2>
            {description && <p className="text-xs text-muted-foreground mt-0.5">{description}</p>}
          </div>
        </div>
        {action}
      </div>
      {children}
    </section>
  );
}
