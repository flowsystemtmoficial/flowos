"use client";

// Coluna lateral da Central de Comando: os números de hoje e as últimas telas.
import { History } from "lucide-react";
import { useState } from "react";
import { fee, isPaying, money, useTenants } from "@/lib/imob-gestao/tenants";
import { cn } from "@/lib/utils";
import { SCREENS, ZONES, type Screen } from "./menu";
import { usePendencias } from "./usePendencias";

const RECENT_KEY = "imob_gestao_recentes";
const MAX_RECENT = 5;

function readRecent(): string[] {
  try {
    const saved: unknown = JSON.parse(window.localStorage.getItem(RECENT_KEY) ?? "[]");
    return Array.isArray(saved) ? saved.filter((h): h is string => typeof h === "string") : [];
  } catch {
    return [];
  }
}

/** Guarda a tela visitada; uma a mais que o exibido, porque a atual não aparece na lista. */
export function saveRecent(href: string) {
  const next = [href, ...readRecent().filter((h) => h !== href)].slice(0, MAX_RECENT + 1);
  window.localStorage.setItem(RECENT_KEY, JSON.stringify(next));
}

const SIGNALS = [
  { href: "/gestao/clientes", label: "Atrasos" },
  { href: "/gestao/logs-erros", label: "Erros abertos" },
  { href: "/gestao/suporte", label: "Chamados" },
  { href: "/gestao/tarefas", label: "Tarefas de hoje" },
];

const HEADING = "pb-1.5 text-[10px] font-bold uppercase tracking-widest text-muted-foreground";

export function CommandPanel({ current, onGo }: { current?: string; onGo: (href: string) => void }) {
  const tenants = useTenants();
  const { sections, loading } = usePendencias();
  const [saved] = useState(readRecent);

  const mrr = tenants.data?.filter(isPaying).reduce((total, t) => total + fee(t), 0);
  const recent = saved
    .filter((href) => href !== current)
    .map((href) => SCREENS.find((s) => s.href === href))
    .filter((s): s is Screen => !!s)
    .slice(0, MAX_RECENT);

  return (
    <aside
      className="hidden w-60 shrink-0 overflow-y-auto border-l border-border bg-muted/30 p-3 [scrollbar-width:none] md:block [&::-webkit-scrollbar]:hidden"
      // Sem isto o Enter num botão daqui abriria o item selecionado na lista.
      onKeyDown={(e) => e.key === "Enter" && e.stopPropagation()}
    >
      <p className={HEADING}>Hoje</p>
      <button type="button" onClick={() => onGo("/gestao/financeiro/visao-geral")} className="w-full cursor-pointer rounded-lg border border-border bg-card p-2.5 text-left hover:border-primary/60">
        <span className="block text-[11px] text-muted-foreground">MRR</span>
        <span className="block text-lg font-bold tabular-nums text-emerald-500">{tenants.isError ? "—" : mrr === undefined ? "…" : money(mrr)}</span>
      </button>

      <div className="mt-2 grid grid-cols-2 gap-2">
        {SIGNALS.map(({ href, label }) => {
          const section = sections.find((s) => s.href === href);
          if (!section) return null;
          const count = section.items.length;
          // Sem resposta não é "zerado": nada fica verde antes da hora.
          const unknown = section.failed || (loading && !count);
          const color = unknown ? "text-muted-foreground" : !count ? "text-emerald-500" : section.tone === "red" ? "text-red-500" : "text-amber-400";
          return (
            <button key={href} type="button" onClick={() => onGo(href)} className="cursor-pointer rounded-lg border border-border bg-card p-2 text-left hover:border-primary/60">
              <span className={cn("block text-lg font-bold tabular-nums", color)}>{section.failed ? "—" : unknown ? "…" : count}</span>
              <span className="block text-[11px] leading-tight text-muted-foreground">{label}</span>
            </button>
          );
        })}
      </div>

      {recent.length > 0 && (
        <div className="pt-4">
          <p className={HEADING}>Recentes</p>
          {recent.map((s) => (
            <button key={s.href} type="button" onClick={() => onGo(s.href)} className="flex w-full cursor-pointer items-center gap-2 rounded-lg px-1.5 py-1.5 text-left text-xs hover:bg-muted">
              <s.icon className={cn("size-3.5 shrink-0", s.zone ? ZONES[s.zone].text : "text-primary")} />
              <span className="truncate">{s.label}</span>
              <History aria-hidden className="ml-auto size-3 shrink-0 text-muted-foreground/60" />
            </button>
          ))}
        </div>
      )}
    </aside>
  );
}
