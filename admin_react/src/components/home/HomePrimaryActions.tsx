import { motion } from "framer-motion";
import type { LucideIcon } from "lucide-react";
import { ArrowUpRight, Zap } from "lucide-react";
import { cn } from "@/lib/utils";
import { HomeSectionLabel } from "./HomeSection";

export type HomePrimaryAction = {
  id: string;
  label: string;
  description?: string;
  icon: LucideIcon;
  onClick: () => void;
  disabled?: boolean;
  disabledReason?: string;
};

type HomePrimaryActionsProps = {
  actions: HomePrimaryAction[];
  primaryColor?: string;
  variant?: "default" | "embedded";
};

function ActionsHeader({ embedded }: { embedded: boolean }) {
  if (embedded) {
    return (
      <div className="mb-3">
        <HomeSectionLabel>Ações rápidas</HomeSectionLabel>
        <p className="text-xs text-muted-foreground mt-0.5">Tarefas frequentes em um clique</p>
      </div>
    );
  }

  return (
    <div className="flex items-center gap-2 min-w-0">
      <div className="p-1.5 rounded-lg border shrink-0 bg-orange-500/10 border-orange-500/20">
        <Zap className="w-3.5 h-3.5 text-orange-500" />
      </div>
      <div className="min-w-0">
        <h2 className="text-sm font-bold text-foreground">Ações rápidas</h2>
        <p className="text-xs text-muted-foreground mt-0.5">Tarefas frequentes em um clique</p>
      </div>
    </div>
  );
}

export function HomePrimaryActions({
  actions,
  primaryColor = "#F97316",
  variant = "default",
}: HomePrimaryActionsProps) {
  if (actions.length === 0) return null;

  const isEmbedded = variant === "embedded";
  const gridClass = isEmbedded
    ? "grid-cols-1"
    : "grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4";

  const actionsGrid = (
    <div className={cn("grid gap-2", gridClass)}>
      {actions.map((action, index) => {
        const Icon = action.icon;
        return (
          <motion.div
            key={action.id}
            initial={{ opacity: 0, y: 8 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ delay: index * 0.04, duration: 0.25 }}
            className={cn(!isEmbedded && actions.length === 1 && "sm:col-span-2")}
          >
            <button
              type="button"
              onClick={action.onClick}
              disabled={action.disabled}
              title={action.disabled ? action.disabledReason : undefined}
              className={cn(
                "group relative w-full text-left flex items-center gap-3 rounded-xl border border-card-border bg-card p-3 shadow-card card-accent-top transition-all",
                "hover:scale-[1.01] card-hover-glow hover:border-orange-500/30",
                "disabled:opacity-50 disabled:pointer-events-none disabled:hover:scale-100",
                isEmbedded && "hover:scale-100 bg-muted/20 shadow-none",
              )}
            >
              <div
                className="w-10 h-10 rounded-lg flex items-center justify-center shrink-0 border border-border"
                style={{ backgroundColor: `${primaryColor}18` }}
              >
                <Icon className="w-5 h-5" style={{ color: primaryColor }} />
              </div>
              <div className="min-w-0 flex-1">
                <p className="text-sm font-bold text-foreground group-hover:text-orange-400 transition-colors leading-tight">
                  {action.label}
                </p>
                {action.description && !isEmbedded ? (
                  <p className="text-[11px] text-muted-foreground mt-0.5 line-clamp-2 leading-snug">
                    {action.description}
                  </p>
                ) : action.description && isEmbedded ? (
                  <p className="text-[11px] text-muted-foreground mt-0.5 line-clamp-1 leading-snug">
                    {action.description}
                  </p>
                ) : null}
              </div>
              <ArrowUpRight className="w-3.5 h-3.5 text-orange-500/50 group-hover:text-orange-500 shrink-0 opacity-60 group-hover:opacity-100 transition-all" />
            </button>
          </motion.div>
        );
      })}
    </div>
  );

  if (isEmbedded) {
    return (
      <div>
        <ActionsHeader embedded />
        {actionsGrid}
      </div>
    );
  }

  return (
    <section className="space-y-4">
      <div className="rounded-2xl border border-card-border bg-card p-4 sm:p-5 shadow-card card-accent-top space-y-4 sm:space-y-5">
        <ActionsHeader embedded={false} />
        {actionsGrid}
      </div>
    </section>
  );
}
