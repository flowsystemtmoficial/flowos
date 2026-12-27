"use client";

// Fila de ataque e o alerta de retornos vencidos.
import { BellRing, MessageCircle } from "lucide-react";
import { Empty, Pill } from "@/components/imobgrowth/app/ui";
import { TIER_COLOR } from "../maps/lead";
import { Ring } from "./NextTarget";
import { STATUS, STATUS_COLOR, isDue, lastTouch, type Lead } from "./rules";
import type { Outreach } from "./useOutreach";

export function FollowUps({ leads, outreach, onOpen }: { leads: Lead[]; outreach: Outreach; onOpen: (id: string) => void }) {
  if (!leads.length) return null;
  return (
    <section className="space-y-2 rounded-2xl border border-amber-500/40 bg-amber-500/10 p-4">
      <h2 className="flex items-center gap-2 text-sm font-bold text-amber-500">
        <BellRing className="size-4" /> {leads.length === 1 ? "1 retorno para hoje" : `${leads.length} retornos para hoje`}
      </h2>
      <div className="flex gap-2 overflow-x-auto pb-1">
        {leads.map((l) => {
          const url = outreach.link(l);
          return (
            <div key={l.id} className="flex shrink-0 items-center gap-3 rounded-xl border border-border bg-card px-3 py-2">
              <button type="button" onClick={() => onOpen(l.id)} className="cursor-pointer text-left">
                <span className="block max-w-48 truncate text-sm font-semibold">{l.name}</span>
                <span className="block text-xs text-muted-foreground">{STATUS[l.status]} · {lastTouch(l)}</span>
              </button>
              {url && (
                <a href={url} target="_blank" rel="noopener noreferrer" onClick={() => outreach.contact(l)} aria-label={`Retornar para ${l.name} no WhatsApp`}
                  className="rounded-lg bg-emerald-600 p-2 text-white hover:bg-emerald-500">
                  <MessageCircle className="size-4" />
                </a>
              )}
            </div>
          );
        })}
      </div>
    </section>
  );
}

export function Queue({ leads, outreach, onOpen }: { leads: Lead[]; outreach: Outreach; onOpen: (id: string) => void }) {
  if (!leads.length) return <Empty>Nenhum lead encontrado.</Empty>;
  return (
    <ul className="space-y-2">
      {leads.map((l) => {
        const url = outreach.link(l);
        const due = isDue(l);
        return (
          <li key={l.id} className="flex items-center gap-3 rounded-xl border border-l-4 border-border bg-card p-3 transition hover:bg-muted/50"
            style={{ borderLeftColor: due ? "#F59E0B" : STATUS_COLOR[l.status] }}>
            <button type="button" onClick={() => onOpen(l.id)} className="flex min-w-0 flex-1 cursor-pointer items-center gap-3 text-left">
              <Ring value={l.score} max={100} color={TIER_COLOR[l.tier]} size={44}>
                <span className="text-xs font-bold tabular-nums" title="Prioridade (0 a 100)">{l.score}</span>
              </Ring>
              <span className="min-w-0 space-y-1">
                <span className="flex flex-wrap items-center gap-2 text-sm font-semibold">
                  {l.name} <Pill color={STATUS_COLOR[l.status]}>{STATUS[l.status]}</Pill>
                  {due && <Pill color="#F59E0B">retornar</Pill>}
                </span>
                <span className="block text-xs text-muted-foreground">{[l.phone || l.whatsapp || "Sem telefone", l.city, l.niche, lastTouch(l)].filter(Boolean).join(" · ")}</span>
                <span className="flex flex-wrap gap-1.5">{l.reasons.map((r) => <Pill key={r}>{r}</Pill>)}</span>
              </span>
            </button>
            {url && (
              <a href={url} target="_blank" rel="noopener noreferrer" onClick={() => outreach.contact(l)} aria-label={`Chamar ${l.name} no WhatsApp`}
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
