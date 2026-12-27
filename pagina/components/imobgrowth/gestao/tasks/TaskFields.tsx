"use client";

// Controles de um clique do modal de tarefa.
import type { LucideIcon } from "lucide-react";
import type { ReactNode } from "react";
import { cn } from "@/lib/utils";

export function Label({ children }: { children: ReactNode }) {
  return <div className="mb-1.5 text-[11px] font-bold uppercase tracking-widest text-muted-foreground">{children}</div>;
}

/** Escolha única em botões; clicar de novo no marcado limpa. */
export function Choice({ label, options, value, onChange, colors, children }: {
  label: string; options: Record<string, string>; value: string; onChange: (v: string) => void; colors?: Record<string, string>; children?: ReactNode;
}) {
  return (
    <div role="group" aria-label={label}>
      <Label>{label}</Label>
      <div className="flex flex-wrap gap-1.5">
        {Object.entries(options).map(([key, text]) => {
          const on = value === key;
          const color = colors?.[key];
          return (
            <button key={key} type="button" aria-pressed={on} onClick={() => onChange(on ? "" : key)}
              className={cn("flex-1 cursor-pointer whitespace-nowrap rounded-lg border px-2.5 py-1.5 text-xs font-semibold transition",
                on ? "border-primary bg-primary/20 text-foreground" : "border-border text-muted-foreground hover:bg-muted")}
              style={on && color ? { color, borderColor: color, backgroundColor: `${color}22` } : undefined}>
              {text}
            </button>
          );
        })}
      </div>
      {children}
    </div>
  );
}

/** Marcador liga/desliga do cabeçalho. */
export function Toggle({ icon: Icon, label, on, color, onChange }: {
  icon: LucideIcon; label: string; on: boolean; color: string; onChange: (v: boolean) => void;
}) {
  return (
    <button type="button" aria-pressed={on} onClick={() => onChange(!on)}
      className={cn("flex cursor-pointer items-center gap-1.5 rounded-full border px-3 py-1 text-xs font-semibold transition",
        !on && "border-border text-muted-foreground hover:bg-muted")}
      style={on ? { color, borderColor: color, backgroundColor: `${color}22` } : undefined}>
      <Icon className="size-3.5" /> {label}
    </button>
  );
}

/** Quanto a tarefa está pronta para ser executada; só orienta. */
export function Clarity({ checks }: { checks: [label: string, ok: boolean][] }) {
  const missing = checks.filter(([, ok]) => !ok).map(([label]) => label);
  const score = checks.length - missing.length;
  return (
    <div className="min-w-0" aria-live="polite">
      <div className="flex items-center gap-1">
        <span className="mr-1 text-xs font-semibold">Clareza</span>
        {checks.map(([label], i) => (
          <span key={label} className={cn("h-1.5 w-5 rounded-full", i >= score ? "bg-muted" : missing.length ? "bg-primary" : "bg-emerald-500")} />
        ))}
      </div>
      <div className="truncate text-[11px] text-muted-foreground">{missing.length ? `Falta: ${missing.join(", ")}` : "Pronta para executar"}</div>
    </div>
  );
}
