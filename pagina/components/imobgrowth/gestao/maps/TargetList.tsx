"use client";

// Alvos da busca, do mais prioritário para o menos, com abordagem em 1 clique.
import { MessageCircle } from "lucide-react";
import { useEffect, useRef } from "react";
import { whatsappUrl } from "@/lib/imob-gestao/tenants";
import { cn } from "@/lib/utils";
import { Pill } from "../../app/ui";
import { TIER_COLOR, href, type Target } from "./lead";

export function TargetList({ targets, selected, focus, message, approached, onToggle, onFocus, onApproach }: {
  targets: Target[]; selected: string[]; focus: string; message: (t: Target) => string; approached: string[];
  onToggle: (key: string) => void; onFocus: (key: string) => void; onApproach: (t: Target) => void;
}) {
  const list = useRef<HTMLUListElement>(null);
  // Ponto clicado no radar aparece na lista.
  useEffect(() => {
    list.current?.querySelector("[data-focus]")?.scrollIntoView({ block: "nearest", behavior: "smooth" });
  }, [focus]);

  return (
    <ul ref={list} className="space-y-2 lg:max-h-[32rem] lg:overflow-y-auto lg:pr-1">
      {targets.map((t) => {
        const url = whatsappUrl(t.whatsapp);
        const done = approached.includes(t.key);
        return (
          <li key={t.key} data-focus={focus === t.key || undefined} onClick={() => onFocus(t.key)}
            className={cn("flex items-start gap-3 rounded-xl border p-3 transition", focus === t.key ? "border-primary bg-primary/10" : "border-border hover:bg-muted/50")}>
            <input type="checkbox" className="mt-2.5 size-4" aria-label={`Selecionar ${t.name}`} disabled={t.alreadyImported}
              checked={selected.includes(t.key)} onChange={() => onToggle(t.key)} />
            <span className="flex size-10 shrink-0 items-center justify-center rounded-full border-2 text-sm font-bold" title="Prioridade (0 a 100)"
              style={{ borderColor: TIER_COLOR[t.tier], color: TIER_COLOR[t.tier] }}>
              {t.score}
            </span>
            <div className="min-w-0 flex-1 space-y-1">
              <div className="flex flex-wrap items-center gap-2 text-sm font-semibold">
                {t.name || "Sem nome"}
                {done ? <Pill color="#38BDF8">abordado</Pill> : t.alreadyImported && <Pill color="#10B981">no CRM</Pill>}
              </div>
              <div className="text-xs text-muted-foreground">
                {[t.phone || "Sem telefone", t.googleRating ? `★ ${t.googleRating}${t.googleRatingCount ? ` (${t.googleRatingCount})` : ""}` : "", t.address]
                  .filter(Boolean).join(" · ")}
              </div>
              <div className="flex flex-wrap items-center gap-1.5">
                {t.reasons.map((r) => <Pill key={r}>{r}</Pill>)}
                {t.website && <a className="text-xs text-primary" target="_blank" rel="noopener noreferrer" href={href(t.website)}>Site</a>}
                {t.googleMapsUrl && <a className="text-xs text-primary" target="_blank" rel="noopener noreferrer" href={href(t.googleMapsUrl)}>Maps</a>}
              </div>
            </div>
            {url && (
              // Link direto (e não window.open) para o navegador não bloquear como popup.
              <a href={`${url}?text=${encodeURIComponent(message(t))}`} target="_blank" rel="noopener noreferrer" onClick={() => onApproach(t)}
                aria-label={`Abordar ${t.name} no WhatsApp`}
                className="inline-flex shrink-0 items-center gap-1.5 rounded-lg bg-emerald-600 px-3 py-2 text-xs font-semibold text-white transition hover:bg-emerald-500">
                <MessageCircle className="size-4" /> <span className="hidden sm:inline">WhatsApp</span>
              </a>
            )}
          </li>
        );
      })}
    </ul>
  );
}
