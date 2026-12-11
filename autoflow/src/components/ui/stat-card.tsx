import type { LucideIcon } from "lucide-react";

type StatCardProps = {
  label: string;
  value: string;
  sub?: string;
  icon: LucideIcon;
  valueClassName?: string;
};

export function StatCard({
  label,
  value,
  sub,
  icon: Icon,
  valueClassName,
}: StatCardProps) {
  return (
    <div className="min-w-0 w-full h-full rounded-xl border border-card-border bg-card shadow-card p-3 sm:p-4">
      <div className="flex items-center justify-between gap-2 mb-2">
        <span className="text-xs sm:text-sm text-muted-foreground truncate">{label}</span>
        <Icon className="h-3.5 w-3.5 sm:h-4 sm:w-4 shrink-0 text-primary" />
      </div>
      <p
        className={`text-[clamp(0.8125rem,3.8vw,1.5rem)] font-semibold tabular-nums leading-tight ${valueClassName ?? ""}`}
      >
        {value}
      </p>
      <p className="text-xs text-muted-foreground mt-1 truncate min-h-4">
        {sub ?? "\u00A0"}
      </p>
    </div>
  );
}

export function profitTone(value: number | null | undefined): string {
  if (value === null || value === undefined) return "";
  if (value > 0) return "text-success";
  if (value < 0) return "text-destructive";
  return "";
}
