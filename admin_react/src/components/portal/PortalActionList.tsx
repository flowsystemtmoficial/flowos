import type { LucideIcon } from "lucide-react";
import { motion } from "framer-motion";
import { ChevronRight } from "lucide-react";
import { Link } from "wouter";
import { cn } from "@/lib/utils";

export type PortalAction = {
  id: string;
  icon: LucideIcon;
  title: string;
  description: string;
  badge?: string;
  href?: string;
  external?: boolean;
  onClick?: () => void;
  featured?: boolean;
};

type PortalActionListProps = {
  actions: PortalAction[];
  primaryColor: string;
};

export function PortalActionList({ actions, primaryColor }: PortalActionListProps) {
  return (
    <div className="space-y-3">
      {actions.map((action, index) => {
        const Icon = action.icon;
        const inner = (
          <motion.div
            whileTap={{ scale: 0.98 }}
            className={cn(
              "group relative flex w-full items-center gap-4 overflow-hidden rounded-2xl border p-4 text-left transition-all duration-200",
              action.featured
                ? "border-white/15 bg-card/90 shadow-lg"
                : "border-white/8 bg-card/60 hover:border-white/14 hover:bg-card/80",
            )}
            style={
              action.featured
                ? {
                    boxShadow: `0 16px 48px ${primaryColor}18`,
                  }
                : undefined
            }
          >
            {action.featured && (
              <div
                className="pointer-events-none absolute inset-0 opacity-40"
                style={{
                  background: `linear-gradient(120deg, ${primaryColor}15, transparent 55%)`,
                }}
              />
            )}
            <div
              className="relative flex h-14 w-14 shrink-0 items-center justify-center rounded-2xl"
              style={{
                background: `linear-gradient(145deg, ${primaryColor}35, ${primaryColor}10)`,
                color: primaryColor,
              }}
            >
              <Icon className="h-7 w-7" strokeWidth={2} />
            </div>
            <div className="relative min-w-0 flex-1">
              <div className="flex items-center gap-2">
                <p className="text-base font-bold tracking-tight">{action.title}</p>
                {action.badge && (
                  <span
                    className="rounded-md px-1.5 py-0.5 text-[10px] font-black tabular-nums"
                    style={{
                      background: `${primaryColor}22`,
                      color: primaryColor,
                    }}
                  >
                    {action.badge}
                  </span>
                )}
              </div>
              <p className="mt-1 text-sm leading-snug text-muted-foreground">
                {action.description}
              </p>
            </div>
            <ChevronRight className="relative h-5 w-5 shrink-0 text-muted-foreground transition-transform group-hover:translate-x-0.5" />
          </motion.div>
        );

        return (
          <motion.div
            key={action.id}
            initial={{ opacity: 0, y: 12 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ delay: index * 0.07 }}
          >
            {action.href ? (
              action.external ? (
                <a href={action.href} target="_blank" rel="noopener noreferrer" className="block">
                  {inner}
                </a>
              ) : (
                <Link href={action.href} className="block">
                  {inner}
                </Link>
              )
            ) : (
              <button type="button" onClick={action.onClick} className="w-full">
                {inner}
              </button>
            )}
          </motion.div>
        );
      })}
    </div>
  );
}
