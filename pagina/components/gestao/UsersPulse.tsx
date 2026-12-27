"use client";

// Pulso de uso da equipe dos clientes e a fila do que cobrar.
import { ChevronRight, MessageCircle } from "lucide-react";
import { useState } from "react";
import { USAGE, USAGE_KEYS, usageOf, type NextAction, type Usage, type User } from "@/lib/gestao/users";
import { cn } from "@/lib/utils";
import { Card } from "@/components/imobgrowth/app/ui";

const SHOWN = 5;

export function UsageBar({ users, now, className }: { users: User[]; now: number; className?: string }) {
  return (
    <div aria-hidden className={cn("flex h-2 gap-0.5 overflow-hidden rounded-full bg-muted", className)}>
      {USAGE_KEYS.map((key) => {
        const count = users.filter((u) => usageOf(u, now) === key).length;
        return count ? <span key={key} style={{ flexGrow: count, backgroundColor: USAGE[key].color }} /> : null;
      })}
    </div>
  );
}

type Props = {
  users: User[];
  /** Os números vêm da conta de demonstração, por ainda não haver usuário real. */
  demo: boolean;
  now: number;
  filter: Usage | null;
  onFilter: (f: Usage | null) => void;
};

export function UsersPulse({ users, demo, now, filter, onFilter }: Props) {
  const using = users.filter((u) => usageOf(u, now) === "ativo").length;
  const enabled = users.filter((u) => u.active).length;

  return (
    <Card className="space-y-4 bg-linear-to-br from-primary/15 via-card to-card">
      <div className="flex flex-wrap items-end justify-between gap-2">
        <div>
          <h2 className="text-lg font-bold tracking-tight">Pulso de uso</h2>
          <p className="text-xs text-muted-foreground">
            {demo ? "Dados de demonstração: nenhum cliente real tem usuário ainda." : "Equipes dos clientes, sem a demonstração."}
          </p>
        </div>
        <div className="text-right">
          <span className="text-3xl font-bold tabular-nums">{enabled ? Math.round((using / enabled) * 100) : 0}%</span>
          <span className="block text-xs text-muted-foreground">{using} de {enabled} usaram nos últimos 7 dias</span>
        </div>
      </div>

      <UsageBar users={users} now={now} className="h-3" />

      <div className="grid grid-cols-2 gap-2 sm:grid-cols-3 lg:grid-cols-5">
        {USAGE_KEYS.map((key) => {
          const { label, hint, color } = USAGE[key];
          const count = users.filter((u) => usageOf(u, now) === key).length;
          return (
            <button
              key={key}
              type="button"
              aria-pressed={filter === key}
              onClick={() => onFilter(filter === key ? null : key)}
              className={cn(
                "cursor-pointer rounded-xl border bg-card px-3 py-2 text-left hover:bg-muted",
                filter === key ? "border-primary" : "border-border",
              )}
            >
              <span className="flex items-center gap-2">
                <span className="size-2 rounded-full" style={{ backgroundColor: color }} />
                <span className="text-xl font-bold tabular-nums">{count}</span>
              </span>
              <span className="block truncate text-xs font-medium">{label}</span>
              <span className="block truncate text-[11px] text-muted-foreground">{hint}</span>
            </button>
          );
        })}
      </div>
    </Card>
  );
}

export function NextActions({ actions, onOpen }: { actions: NextAction[]; onOpen: (a: NextAction) => void }) {
  const [all, setAll] = useState(false);

  return (
    <Card className="overflow-hidden p-0">
      <div className="flex flex-wrap items-baseline justify-between gap-2 px-4 pt-4">
        <h2 className="text-lg font-bold tracking-tight">Próximas ações</h2>
        <p className="text-xs text-muted-foreground">{actions.length} {actions.length === 1 ? "pendente" : "pendentes"}</p>
      </div>
      {actions.length === 0 ? (
        <p className="px-4 py-5 text-sm text-muted-foreground">Ninguém para cobrar hoje. Todas as equipes estão em dia.</p>
      ) : (
        <ol className="mt-3 divide-y divide-border border-t border-border">
          {(all ? actions : actions.slice(0, SHOWN)).map((a, i) => (
            <li key={a.key} className="flex items-center gap-2 pr-3 hover:bg-muted/50">
              <button type="button" onClick={() => onOpen(a)} className="flex min-w-0 flex-1 cursor-pointer items-center gap-3 py-2.5 pl-4 text-left">
                <span className="flex size-7 shrink-0 items-center justify-center rounded-full text-xs font-bold"
                  style={{ color: a.color, backgroundColor: `${a.color}22` }}>
                  {i + 1}
                </span>
                <span className="min-w-0 flex-1">
                  <span className="block text-sm font-semibold">{a.title}</span>
                  <span className="block truncate text-xs text-muted-foreground">{a.detail}</span>
                </span>
                <ChevronRight className="size-4 shrink-0 text-muted-foreground" />
              </button>
              {a.whatsapp && (
                <a href={a.whatsapp} target="_blank" rel="noreferrer" title="WhatsApp do cliente"
                  className="inline-flex shrink-0 items-center gap-1.5 rounded-lg border border-border px-2.5 py-1.5 text-xs font-semibold hover:bg-muted">
                  <MessageCircle className="size-3.5" />
                  <span className="sr-only sm:not-sr-only">WhatsApp</span>
                </a>
              )}
            </li>
          ))}
        </ol>
      )}
      {actions.length > SHOWN && (
        <button type="button" onClick={() => setAll(!all)} className="w-full cursor-pointer border-t border-border py-2 text-xs font-semibold text-primary hover:bg-muted/50">
          {all ? "Mostrar menos" : `Ver todas (${actions.length})`}
        </button>
      )}
    </Card>
  );
}
