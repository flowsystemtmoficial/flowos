"use client";

import { Rocket } from "lucide-react";
import { cn } from "@/lib/utils";
import { Btn } from "@/components/imobgrowth/app/ui";
import type { Draft } from "./useDraft";

export function PublishBar({ d }: { d: Draft }) {
  const title = !d.publishedAt ? "Ainda não publicado: o site mostra os planos padrão"
    : d.unsaved ? `${d.diff.length} ${d.diff.length === 1 ? "mudança ainda não está" : "mudanças ainda não estão"} no site`
    : "É isto que está no site";

  return (
    <div className={cn(
      "sticky top-[var(--gestao-header,3.5rem)] z-10 flex flex-wrap items-center justify-between gap-3 rounded-2xl border bg-card/95 px-4 py-3 backdrop-blur",
      d.unsaved ? "border-amber-500/60 shadow-lg shadow-amber-500/10" : "border-emerald-500/30",
    )}>
      <div className="flex min-w-0 flex-1 items-center gap-3">
        <span className={cn("size-2.5 shrink-0 rounded-full", d.unsaved ? "animate-pulse bg-amber-500 motion-reduce:animate-none" : "bg-emerald-500")} />
        <div className="min-w-0">
          <div className="text-sm font-bold">{title}</div>
          <div className="truncate text-xs text-muted-foreground" title={d.diff.join("\n")}>
            {d.unsaved ? d.diff.join(" · ")
              : d.publishedAt ? `Publicado em ${new Date(d.publishedAt).toLocaleString("pt-BR")}${d.publishedBy ? ` por ${d.publishedBy}` : ""}` : ""}
          </div>
        </div>
      </div>
      <div className="flex gap-2">
        {d.changed && <Btn variant="ghost" disabled={d.busy} onClick={d.discard}>Descartar</Btn>}
        <Btn loading={d.busy} disabled={!d.unsaved || !d.draft.plans.length} onClick={d.publish}>
          <Rocket className="size-4" /> Publicar
        </Btn>
      </div>
    </div>
  );
}
