"use client";

"use client";

import { Pencil, Plus } from "lucide-react";
import { useEffect, useState, type ReactNode } from "react";
import { cn } from "@/lib/utils";

/** Barra fixa com os atos; destaca o que está na tela. */
export function ActNav({ acts, label }: { acts: readonly (readonly [string, string])[]; label: string }) {
  const [current, setCurrent] = useState<string>(acts[0][0]);
  useEffect(() => {
    const observer = new IntersectionObserver(
      (entries) => entries.forEach((e) => e.isIntersecting && setCurrent(e.target.id)),
      { rootMargin: "-30% 0px -60% 0px" },
    );
    acts.forEach(([id]) => {
      const el = document.getElementById(id);
      if (el) observer.observe(el);
    });
    return () => observer.disconnect();
  }, [acts]);
  return (
    <nav aria-label={label} className="sticky z-10 -mx-4 flex gap-1 overflow-x-auto border-b border-border bg-background/90 px-4 py-2 backdrop-blur md:-mx-6 md:px-6"
      style={{ top: "var(--gestao-header, 56px)" }}>
      {acts.map(([id, name], i) => (
        <button key={id} type="button" aria-current={current === id ? "true" : undefined}
          onClick={() => document.getElementById(id)?.scrollIntoView({ behavior: "smooth" })}
          className={cn("shrink-0 cursor-pointer rounded-full px-3 py-1.5 text-xs font-bold", current === id ? "bg-primary text-primary-foreground" : "text-muted-foreground hover:bg-muted")}>
          {i + 1}. {name}
        </button>
      ))}
    </nav>
  );
}

/** Um ato da tela: número, título, pergunta que ele responde e conteúdo. */
export function Act({ id, step, title, question, action, children }: {
  id: string; step: number; title: string; question: string; action?: ReactNode; children: ReactNode;
}) {
  return (
    <section id={id} className="space-y-4 pt-4" style={{ scrollMarginTop: "calc(var(--gestao-header, 56px) + 3.5rem)" }}>
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div className="flex items-center gap-3">
          <span aria-hidden className="text-4xl font-black tabular-nums text-primary/30">{String(step).padStart(2, "0")}</span>
          <div>
            <h2 className="text-xl font-black tracking-tight">{title}</h2>
            <p className="text-sm text-muted-foreground">{question}</p>
          </div>
        </div>
        {action}
      </div>
      {children}
    </section>
  );
}

export function EditButton({ label, onClick, className }: { label: string; onClick: () => void; className?: string }) {
  return (
    <button type="button" onClick={onClick} aria-label={label} title={label}
      className={cn("shrink-0 cursor-pointer rounded-md p-1.5 text-muted-foreground hover:bg-muted hover:text-foreground", className)}>
      <Pencil className="size-3.5" />
    </button>
  );
}

export function AddButton({ label, onClick }: { label: string; onClick: () => void }) {
  return (
    <button type="button" onClick={onClick}
      className="flex cursor-pointer items-center gap-1 rounded-full border border-dashed border-border px-3 py-1.5 text-xs font-semibold text-muted-foreground hover:border-primary hover:text-foreground">
      <Plus className="size-3.5" /> {label}
    </button>
  );
}

export const Kicker = ({ children, className }: { children: ReactNode; className?: string }) => (
  <p className={cn("text-[11px] font-black uppercase tracking-[0.2em] text-muted-foreground", className)}>{children}</p>
);
