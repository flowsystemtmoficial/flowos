import { Link } from "wouter";
import { motion } from "framer-motion";
import type { LucideIcon } from "lucide-react";
import { cn } from "@/lib/utils";

export type HomePulseMetric = {
  id: string;
  label: string;
  value: string;
  sub?: string;
  subClassName?: string;
  valueClassName?: string;
  href?: string;
  icon: LucideIcon;
  tone?: "default" | "success" | "danger" | "warning";
};

type HomePulseStripProps = {
  metrics: HomePulseMetric[];
  loading?: boolean;
};

function pulseGridClass(count: number): string {
  if (count <= 1) return "grid-cols-1";
  if (count === 2) return "grid-cols-1 sm:grid-cols-2";
  return "grid-cols-1 sm:grid-cols-2 lg:grid-cols-3";
}

function PulseSkeleton() {
  return (
    <div className="rounded-2xl border border-card-border bg-card p-4 animate-pulse h-[88px]" />
  );
}

export function HomePulseStrip({ metrics, loading }: HomePulseStripProps) {
  const gridClass = pulseGridClass(loading ? 3 : metrics.length);

  if (loading) {
    return (
      <div className={cn("grid gap-3", gridClass)}>
        <PulseSkeleton />
        <PulseSkeleton />
        <PulseSkeleton />
      </div>
    );
  }

  return (
    <div className={cn("grid gap-3", gridClass)}>
      {metrics.map((m, i) => {
        const Icon = m.icon;
        const inner = (
          <motion.div
            initial={{ opacity: 0, scale: 0.98 }}
            animate={{ opacity: 1, scale: 1 }}
            transition={{ delay: i * 0.05 }}
            className={cn(
              "rounded-2xl border border-card-border bg-card p-4 shadow-card card-accent-top card-hover-glow transition-all",
              m.href && "cursor-pointer",
              m.tone === "success" && "border-emerald-500/20",
              m.tone === "danger" && "border-red-500/25",
              m.tone === "warning" && "border-amber-500/25",
            )}
          >
            <div className="flex items-center gap-2 mb-2">
              <div
                className={cn(
                  "w-8 h-8 rounded-lg flex items-center justify-center",
                  m.tone === "success" && "bg-emerald-500/10",
                  m.tone === "danger" && "bg-red-500/10",
                  m.tone === "warning" && "bg-amber-500/10",
                  (!m.tone || m.tone === "default") && "bg-primary/10",
                )}
              >
                <Icon
                  className={cn(
                    "w-4 h-4",
                    m.tone === "success" && "text-emerald-500",
                    m.tone === "danger" && "text-red-500",
                    m.tone === "warning" && "text-amber-500",
                    (!m.tone || m.tone === "default") && "text-primary",
                  )}
                />
              </div>
              <p className="text-[10px] font-bold uppercase tracking-wider text-muted-foreground truncate">
                {m.label}
              </p>
            </div>
            <p
              className={cn(
                "text-xl sm:text-2xl font-black truncate",
                m.tone === "success" && "text-emerald-500",
                m.tone === "danger" && "text-red-500",
                m.tone === "warning" && "text-amber-500",
                m.valueClassName,
              )}
            >
              {m.value}
            </p>
            {m.sub ? (
              <p
                className={cn(
                  "text-xs text-muted-foreground mt-1 line-clamp-2",
                  m.subClassName,
                )}
              >
                {m.sub}
              </p>
            ) : null}
          </motion.div>
        );

        if (m.href) {
          return (
            <Link key={m.id} href={m.href} className="block">
              {inner}
            </Link>
          );
        }
        return <div key={m.id}>{inner}</div>;
      })}
    </div>
  );
}
