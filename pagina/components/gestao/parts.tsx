"use client";

import { cn } from "@/lib/utils";
import { Card } from "@/components/imobgrowth/app/ui";

export function Kpi({ label, value, hint, color }: { label: string; value: string | number; hint?: string; color?: string }) {
  return (
    <Card>
      <div className="text-xs text-muted-foreground">{label}</div>
      <div className="mt-1 text-xl font-bold" style={color ? { color } : undefined}>{value}</div>
      {hint && <div className="text-xs text-muted-foreground">{hint}</div>}
    </Card>
  );
}

export function Chips({ options, value, onChange }: { options: Record<string, string>; value: string; onChange: (v: string) => void }) {
  return (
    <div className="flex flex-wrap gap-2">
      {Object.entries(options).map(([key, label]) => (
        <button
          key={key}
          type="button"
          aria-pressed={value === key}
          onClick={() => onChange(key)}
          className={cn(
            "cursor-pointer rounded-full border px-3 py-1 text-xs font-semibold",
            value === key ? "border-primary bg-primary/15" : "border-border text-muted-foreground hover:bg-muted",
          )}
        >
          {label}
        </button>
      ))}
    </div>
  );
}

export function Avatar({ name, url }: { name: string; url?: string | null }) {
  return (
    <span className="relative flex size-10 shrink-0 items-center justify-center overflow-hidden rounded-full bg-primary/15 text-sm font-bold uppercase text-primary">
      {name[0] ?? "?"}
      {/* URL quebrada some e deixa a inicial à mostra. */}
      {url && (
        // eslint-disable-next-line @next/next/no-img-element
        <img key={url} src={url} alt="" className="absolute inset-0 size-full object-cover" onError={(e) => (e.currentTarget.style.display = "none")} />
      )}
    </span>
  );
}

export const Progress = ({ done, total, color }: { done: number; total: number; color?: string }) => (
  <div className="h-1.5 overflow-hidden rounded-full bg-muted">
    <div className="h-full bg-primary" style={{ width: `${total ? (done / total) * 100 : 0}%`, backgroundColor: color }} />
  </div>
);
